import { Timestamp } from "firebase-admin/firestore";
import { db } from "./firebase";

interface AuditEventInput {
  timestamp: Timestamp;
  actorUid: string;
  accion: string;
  entidadId: string;
  detalle: Record<string, unknown>;
}

export function writeAuditEvent(
  transaction: FirebaseFirestore.Transaction,
  event: AuditEventInput,
): void {
  transaction.create(db.collection("auditoria").doc(), event);
}
