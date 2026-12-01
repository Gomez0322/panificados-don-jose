import { createHash } from "node:crypto";
import { CallableRequest, HttpsError } from "firebase-functions/v2/https";

export function readString(value: unknown): string | undefined {
  return typeof value === "string" && value.trim() ? value.trim() : undefined;
}

export function readNumber(value: unknown, fallback?: number): number {
  if (typeof value === "number" && Number.isFinite(value)) return value;
  if (fallback !== undefined) return fallback;
  throw new HttpsError("failed-precondition", "Un valor numérico almacenado no es válido.");
}

export function asRecord(value: unknown): Record<string, unknown> {
  if (value !== null && typeof value === "object" && !Array.isArray(value)) {
    return value as Record<string, unknown>;
  }
  throw new HttpsError("invalid-argument", "La solicitud no tiene un formato válido.");
}

export function requiredString(value: unknown, message: string): string {
  const result = readString(value);
  if (!result) throw new HttpsError("invalid-argument", message);
  return result;
}

export function requiredIdempotencyKey(value: unknown): string {
  const key = requiredString(value, "La clave de idempotencia es obligatoria.");
  if (key.length < 16 || key.length > 128 || !/^[A-Za-z0-9._:-]+$/.test(key)) {
    throw new HttpsError("invalid-argument", "La clave de idempotencia no es válida.");
  }
  return key;
}

export function hashValue(value: string): string {
  return createHash("sha256").update(value).digest("hex");
}

export function createAddressSnapshot(
  address: FirebaseFirestore.DocumentData,
): Record<string, string | null> {
  return {
    calle: requiredString(address.calle, "La dirección no tiene calle."),
    numero: readString(address.numero) ?? null,
    ciudad: requiredString(address.ciudad, "La dirección no tiene ciudad."),
    provincia: readString(address.provincia) ?? null,
    codigoPostal: readString(address.codigoPostal) ?? null,
    referencia: readString(address.referencia) ?? null,
  };
}

export function parseOrderItems(value: unknown): Array<{ productId: string; quantity: number }> {
  if (!Array.isArray(value) || value.length === 0 || value.length > 30) {
    throw new HttpsError("invalid-argument", "El pedido debe incluir entre 1 y 30 productos.");
  }
  const items = value.map((rawItem) => {
    const item = asRecord(rawItem);
    const productId = requiredString(item.productId, "Un producto del pedido no es válido.");
    const quantity = item.quantity;
    if (typeof quantity !== "number" || !Number.isInteger(quantity) || quantity < 1 || quantity > 99) {
      throw new HttpsError("invalid-argument", "La cantidad solicitada no es válida.");
    }
    return { productId, quantity };
  });
  if (new Set(items.map((item) => item.productId)).size !== items.length) {
    throw new HttpsError("invalid-argument", "El pedido contiene productos repetidos.");
  }
  return items;
}

export function requireVerifiedAuth(request: CallableRequest<unknown>) {
  const auth = request.auth;
  if (!auth) {
    throw new HttpsError("unauthenticated", "Se requiere una sesión autenticada.");
  }
  if (isEmailVerificationRequired() && auth.token.email_verified !== true) {
    throw new HttpsError("permission-denied", "Verificá tu correo antes de continuar.");
  }
  return auth;
}

export function isEmailVerificationRequired(): boolean {
  return process.env.REQUIRE_EMAIL_VERIFICATION?.trim().toLowerCase() === "true";
}

export function requireAdmin(request: CallableRequest<unknown>) {
  const auth = requireVerifiedAuth(request);
  if (auth.token.admin !== true) {
    throw new HttpsError("permission-denied", "Se requiere autorización administrativa.");
  }
  return auth;
}

