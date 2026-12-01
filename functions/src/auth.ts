import { getAuth } from "firebase-admin/auth";
import { FieldValue, QueryDocumentSnapshot, Timestamp } from "firebase-admin/firestore";
import { HttpsError, onCall } from "firebase-functions/v2/https";
import { writeAuditEvent } from "./shared/audit";
import { db } from "./shared/firebase";
import {
  isEmailVerificationRequired,
  readString,
  requireVerifiedAuth,
} from "./shared/helpers";

export const finalizeAccountProfile = onCall(async (request) => {
  const auth = requireVerifiedAuth(request);
  const requireEmailVerification = isEmailVerificationRequired();
  const uid = auth.uid;
  const tokenEmail = auth.token.email;
  if (typeof tokenEmail !== "string") {
    throw new HttpsError("permission-denied", "La cuenta no tiene un correo válido.");
  }

  const normalizedEmail = normalizeEmail(tokenEmail);
  const authUser = await getAuth().getUser(uid);
  if (
    (requireEmailVerification && !authUser.emailVerified) ||
    !authUser.email ||
    normalizeEmail(authUser.email) !== normalizedEmail
  ) {
    throw new HttpsError("permission-denied", "La identidad no coincide con el correo verificado.");
  }

  const profile = await db.runTransaction(async (transaction) => {
    const userByEmail = await findProfileByEmail(
      transaction,
      "usuarios",
      normalizedEmail,
    );
    const clientByEmail = await findProfileByEmail(
      transaction,
      "clientes",
      normalizedEmail,
    );
    const userByUid = await findSingle(transaction, "usuarios", "authUid", uid);
    const clientByUid = await findSingle(transaction, "clientes", "authUid", uid);
    const [adminAccess, accessDocument] = await Promise.all([
      transaction.get(db.collection("admin_allowlist").doc(uid)),
      transaction.get(db.collection("user_access").doc(uid)),
    ]);

    const userDocument = chooseProfile(userByUid, userByEmail);
    const clientDocument = chooseProfile(clientByUid, clientByEmail);
    assertAvailableForUid(userDocument, uid);
    assertAvailableForUid(clientDocument, uid);

    const userData = userDocument?.data();
    const clientData = clientDocument?.data();
    if (userData?.activo === false || clientData?.activo === false) {
      throw new HttpsError("failed-precondition", "La cuenta está inactiva.");
    }

    const userId = userDocument?.id ?? `usuario-${uid}`;
    const clientId = clientDocument?.id ?? `cliente-${uid}`;
    const legacyRole = readString(userData?.rol);
    const isAdmin = adminAccess.exists;
    const role = isAdmin
      ? "administrador"
      : legacyRole === "repartidor"
        ? "repartidor"
        : "vendedor";
    const linkedClientId =
      role === "administrador" && !clientDocument ? null : clientId;
    if (accessDocument.exists) {
      const currentAccess = accessDocument.data();
      const currentUserId = readString(currentAccess?.userId);
      const currentClientId = readString(currentAccess?.clientId) ?? null;
      if (currentUserId !== userId || currentClientId !== linkedClientId) {
        throw new HttpsError("already-exists", "La cuenta ya está vinculada a otro perfil.");
      }
    }

    const name =
      readString(userData?.nombre) ??
      readString(clientData?.nombre) ??
      authUser.displayName?.trim();
    if (!name) {
      throw new HttpsError("failed-precondition", "No se encontró un nombre de perfil.");
    }

    if (userDocument) {
      transaction.update(userDocument.ref, {
        authUid: uid,
        email: normalizedEmail,
        emailNormalizado: normalizedEmail,
        passwordHash: FieldValue.delete(),
        rol: role,
        activo: true,
      });
    } else {
      transaction.create(db.collection("usuarios").doc(userId), {
        nombre: name,
        email: normalizedEmail,
        emailNormalizado: normalizedEmail,
        authUid: uid,
        rol: role,
        activo: true,
      });
    }

    if (clientDocument) {
      transaction.update(clientDocument.ref, {
        authUid: uid,
        email: normalizedEmail,
        emailNormalizado: normalizedEmail,
        passwordHash: FieldValue.delete(),
        activo: true,
      });
    } else if (role !== "administrador") {
      transaction.create(db.collection("clientes").doc(clientId), {
        nombre: name,
        apellido: "",
        email: normalizedEmail,
        emailNormalizado: normalizedEmail,
        authUid: uid,
        activo: true,
      });
    }

    transaction.set(db.collection("user_access").doc(uid), {
      userId,
      clientId: linkedClientId,
      updatedAt: FieldValue.serverTimestamp(),
    });

    const linkedProfile =
      !userDocument ||
      userData?.authUid !== uid ||
      userData?.email !== normalizedEmail ||
      userData?.emailNormalizado !== normalizedEmail ||
      userData?.activo !== true ||
      (clientDocument !== null &&
        (clientData?.authUid !== uid ||
          clientData?.email !== normalizedEmail ||
          clientData?.emailNormalizado !== normalizedEmail ||
          clientData?.activo !== true)) ||
      (linkedClientId !== null && !clientDocument);
    const roleChanged = userData?.rol !== role || userData?.authUid !== uid;
    if (linkedProfile) {
      writeAuditEvent(transaction, {
        timestamp: Timestamp.now(),
        actorUid: uid,
        accion: "perfil.vinculado",
        entidadId: uid,
        detalle: { userId, clientId: linkedClientId },
      });
    }
    if (roleChanged) {
      writeAuditEvent(transaction, {
        timestamp: Timestamp.now(),
        actorUid: uid,
        accion: "perfil.rol_sincronizado",
        entidadId: uid,
        detalle: {
          rolAnterior: readString(userData?.rol) ?? null,
          rolNuevo: role,
          autorizadoPorAllowlist: isAdmin,
        },
      });
    }

    return { userId, clientId: linkedClientId, role, isAdmin };
  });

  const claims = { ...(authUser.customClaims ?? {}) };
  if (profile.isAdmin) {
    claims.admin = true;
  } else {
    delete claims.admin;
  }
  await getAuth().setCustomUserClaims(uid, claims);

  return { userId: profile.userId, clientId: profile.clientId };
});

async function findSingle(
  transaction: FirebaseFirestore.Transaction,
  collection: string,
  field: string,
  value: string,
): Promise<QueryDocumentSnapshot | null> {
  const snapshot = await transaction.get(
    db.collection(collection).where(field, "==", value).limit(2),
  );
  if (snapshot.size > 1) {
    throw new HttpsError("failed-precondition", "Hay perfiles duplicados para esta cuenta.");
  }
  return snapshot.docs[0] ?? null;
}

async function findProfileByEmail(
  transaction: FirebaseFirestore.Transaction,
  collection: string,
  normalizedEmail: string,
): Promise<QueryDocumentSnapshot | null> {
  const [byNormalizedEmail, byLegacyEmail] = await Promise.all([
    findSingle(transaction, collection, "emailNormalizado", normalizedEmail),
    findSingle(transaction, collection, "email", normalizedEmail),
  ]);
  if (
    byNormalizedEmail &&
    byLegacyEmail &&
    byNormalizedEmail.id !== byLegacyEmail.id
  ) {
    throw new HttpsError(
      "failed-precondition",
      "Hay perfiles duplicados para esta cuenta.",
    );
  }
  const directMatch = byNormalizedEmail ?? byLegacyEmail;
  if (directMatch) return directMatch;

  const collectionSnapshot = await transaction.get(db.collection(collection));
  const normalizedMatches = collectionSnapshot.docs.filter((document) => {
    const data = document.data();
    return (
      normalizeEmail(readString(data.email) ?? "") === normalizedEmail ||
      normalizeEmail(readString(data.emailNormalizado) ?? "") === normalizedEmail
    );
  });
  if (normalizedMatches.length > 1) {
    throw new HttpsError("failed-precondition", "Hay perfiles duplicados para esta cuenta.");
  }
  return normalizedMatches[0] ?? null;
}

function chooseProfile(
  byUid: QueryDocumentSnapshot | null,
  byEmail: QueryDocumentSnapshot | null,
): QueryDocumentSnapshot | null {
  if (byUid && byEmail && byUid.id !== byEmail.id) {
    throw new HttpsError("failed-precondition", "La cuenta tiene perfiles vinculados en conflicto.");
  }
  return byUid ?? byEmail;
}

function assertAvailableForUid(
  profile: QueryDocumentSnapshot | null,
  uid: string,
): void {
  const existingUid = readString(profile?.data().authUid);
  if (existingUid && existingUid !== uid) {
    throw new HttpsError("already-exists", "El perfil ya pertenece a otra cuenta.");
  }
}

function normalizeEmail(email: string): string {
  return email.trim().toLowerCase();
}
