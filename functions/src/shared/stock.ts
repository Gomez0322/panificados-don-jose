import { HttpsError } from "firebase-functions/v2/https";
import { Timestamp } from "firebase-admin/firestore";
import { db } from "./firebase";
import { readNumber, readString } from "./helpers";

export const RESERVATION_TTL_MS = 30 * 60 * 1000;

/** Qué hacer con el stock reservado de un pedido. */
export type StockMode = "release" | "consume" | "restore";

interface StockUpdate {
  reference: FirebaseFirestore.DocumentReference;
  productId: string;
  quantity: number;
  previousAvailable: number;
  previousReserved: number;
  available: number;
  reserved: number;
}

export interface StockPlan {
  updates: StockUpdate[];
}

/**
 * Lee (solo lectura) los detalles del pedido y el stock de cada producto, y
 * calcula los nuevos valores. Debe invocarse ANTES de cualquier escritura de la
 * transacción. `release` devuelve la reserva, `consume` descuenta existencias y
 * `restore` repone las existencias que ya se habían consumido.
 */
export async function planStockChange(
  transaction: FirebaseFirestore.Transaction,
  orderId: string,
  mode: StockMode,
): Promise<StockPlan> {
  const detailsSnapshot = await transaction.get(
    db.collection("detalles_pedido").where("pedidoId", "==", orderId),
  );
  if (detailsSnapshot.empty) {
    throw new HttpsError("failed-precondition", "El pedido no tiene detalles de stock.");
  }
  const quantities = new Map<string, number>();
  for (const detail of detailsSnapshot.docs) {
    const productId = readString(detail.data().productoId);
    const quantity = readNumber(detail.data().cantidad);
    if (!productId || !Number.isInteger(quantity) || quantity <= 0) {
      throw new HttpsError("failed-precondition", "Los detalles del pedido no son válidos.");
    }
    quantities.set(productId, (quantities.get(productId) ?? 0) + quantity);
  }

  const entries = [...quantities.entries()];
  const snapshots = await Promise.all(
    entries.map(([productId]) =>
      transaction.get(db.collection("stock").where("productoId", "==", productId).limit(2)),
    ),
  );
  const updates = entries.map(([productId, quantity], index) => {
    const snapshot = snapshots[index];
    if (snapshot.size !== 1) {
      throw new HttpsError("failed-precondition", "No se pudo validar el stock reservado.");
    }
    const stock = snapshot.docs[0].data();
    const available = readNumber(stock.cantidadDisponible);
    const reserved = readNumber(stock.cantidadReservada, 0);
    if (
      !Number.isInteger(available) ||
      available < 0 ||
      !Number.isInteger(reserved) ||
      (mode !== "restore" && reserved < quantity) ||
      reserved > available ||
      (mode === "consume" && available < quantity) ||
      (mode === "restore" && available + quantity < reserved)
    ) {
      throw new HttpsError("failed-precondition", "El stock reservado no coincide con el pedido.");
    }
    return {
      reference: snapshot.docs[0].ref,
      productId,
      quantity,
      previousAvailable: available,
      previousReserved: reserved,
      available: mode === "consume"
        ? available - quantity
        : mode === "restore"
          ? available + quantity
          : available,
      reserved: mode === "restore" ? reserved : reserved - quantity,
    };
  });
  return { updates };
}

/** Escribe el plan calculado por `planStockChange`. */
export function applyStockPlan(
  transaction: FirebaseFirestore.Transaction,
  plan: StockPlan,
  at: Timestamp,
): void {
  for (const update of plan.updates) {
    transaction.update(update.reference, {
      cantidadDisponible: update.available,
      cantidadReservada: update.reserved,
      ultimaActualizacion: at,
    });
  }
}
