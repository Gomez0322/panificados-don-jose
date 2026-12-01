import { Timestamp } from "firebase-admin/firestore";
import { HttpsError, onCall } from "firebase-functions/v2/https";
import { db } from "../shared/firebase";
import { asRecord, readNumber, readString, requiredString, requireVerifiedAuth } from "../shared/helpers";
import { normalizeOrderState } from "../shared/order_state";
import { FUNCTIONS_BASE_URL, MERCADOPAGO_ACCESS_TOKEN, MP_USE_SANDBOX } from "./config";
import { MercadoPagoRestGateway } from "./gateway";
import { PagoOrden, PaymentGateway, PreferenceItem } from "./types";

export const MERCADOPAGO_METHOD_ID = "mercadopago";
const OPEN_PAGO_STATES = ["pending", "rejected", "cancelled"];

export interface CreatePreferenceParams {
  gateway: PaymentGateway;
  uid: string;
  email?: string;
  orderId: string;
  functionsBaseUrl: string;
  useSandbox: boolean;
  now?: Timestamp;
}

export interface CreatePreferenceResult {
  preferenceId: string;
  checkoutUrl: string;
}

function pickUrl(stored: { initPoint?: string; sandboxInitPoint?: string }, sandbox: boolean): string {
  return (sandbox && stored.sandboxInitPoint ? stored.sandboxInitPoint : stored.initPoint) ?? "";
}

/**
 * Crea (o reutiliza) la preferencia de Checkout Pro para una orden. Los montos
 * se toman SIEMPRE de Firestore (detalles del pedido calculados en createOrder),
 * nunca de lo que envía el cliente.
 */
export async function createPreferenceForOrder(params: CreatePreferenceParams): Promise<CreatePreferenceResult> {
  const { gateway, uid, orderId } = params;
  const now = params.now ?? Timestamp.now();
  const orderRef = db.collection("pedidos").doc(orderId);

  const [accessSnap, orderSnap] = await Promise.all([
    db.collection("user_access").doc(uid).get(),
    orderRef.get(),
  ]);
  const clientId = readString(accessSnap.data()?.clientId);
  const order = orderSnap.data();
  if (!clientId || !order || order.clienteId !== clientId) {
    throw new HttpsError("permission-denied", "El pedido no pertenece a esta cuenta.");
  }
  assertPayable(order, now);

  const existing = (order.pago ?? null) as Partial<PagoOrden> | null;
  if (existing?.metodo === "mercadopago" && existing.preferenceId && existing.initPoint) {
    return { preferenceId: existing.preferenceId, checkoutUrl: pickUrl(existing, params.useSandbox) };
  }

  // Ítems desde Firestore: detalles del pedido + nombre actual del producto.
  const detailsSnap = await db.collection("detalles_pedido").where("pedidoId", "==", orderId).get();
  if (detailsSnap.empty) throw new HttpsError("failed-precondition", "El pedido no tiene productos.");
  const productSnaps = await Promise.all(
    detailsSnap.docs.map((detail) => db.collection("productos").doc(String(detail.data().productoId)).get()),
  );
  const items: PreferenceItem[] = detailsSnap.docs.map((detail, index) => {
    const data = detail.data();
    const quantity = readNumber(data.cantidad);
    const unitPrice = readNumber(data.precioUnitario);
    if (!Number.isInteger(quantity) || quantity <= 0 || unitPrice < 0) {
      throw new HttpsError("failed-precondition", "Los detalles del pedido no son válidos.");
    }
    return {
      id: String(data.productoId),
      title: readString(productSnaps[index].data()?.nombre) ?? "Producto",
      quantity,
      unitPrice,
      currencyId: "ARS",
    };
  });
  const totalCents = items.reduce((sum, item) => sum + Math.round(item.unitPrice * 100) * item.quantity, 0);
  if (totalCents <= 0 || totalCents !== Math.round(readNumber(order.total) * 100)) {
    throw new HttpsError("failed-precondition", "El total del pedido no coincide con sus productos.");
  }

  const base = params.functionsBaseUrl.replace(/\/+$/, "");
  const returnUrl = (result: string) =>
    `${base}/checkoutReturn?result=${result}&orderId=${encodeURIComponent(orderId)}`;
  const expiresAt = order.expiresAt as Timestamp;
  const preference = await gateway.createPreference({
    items,
    externalReference: orderId,
    payerEmail: params.email,
    backUrls: { success: returnUrl("success"), failure: returnUrl("failure"), pending: returnUrl("pending") },
    notificationUrl: `${base}/mercadoPagoWebhook`,
    expirationDateTo: expiresAt.toDate().toISOString(),
    idempotencyKey: `pref-${orderId}`,
  });

  return db.runTransaction(async (transaction) => {
    const fresh = await transaction.get(orderRef);
    const freshOrder = fresh.data();
    if (!freshOrder) throw new HttpsError("not-found", "No se encontró el pedido.");
    assertPayable(freshOrder, now);
    const freshPago = (freshOrder.pago ?? null) as Partial<PagoOrden> | null;
    if (freshPago?.metodo === "mercadopago" && freshPago.preferenceId && freshPago.initPoint) {
      return { preferenceId: freshPago.preferenceId, checkoutUrl: pickUrl(freshPago, params.useSandbox) };
    }
    const pago: PagoOrden = {
      metodo: "mercadopago",
      estado: "pending",
      monto: totalCents / 100,
      preferenceId: preference.id,
      initPoint: preference.initPoint,
      ...(preference.sandboxInitPoint ? { sandboxInitPoint: preference.sandboxInitPoint } : {}),
      actualizadoEn: now,
    };
    transaction.update(orderRef, { metodoPagoId: MERCADOPAGO_METHOD_ID, pago });
    return { preferenceId: preference.id, checkoutUrl: pickUrl(pago, params.useSandbox) };
  });
}

function assertPayable(order: FirebaseFirestore.DocumentData, now: Timestamp): void {
  const pago = (order.pago ?? null) as Partial<PagoOrden> | null;
  if (normalizeOrderState(order.estado) !== "pendiente_pago" || order.stockReservationActive !== true) {
    throw new HttpsError("failed-precondition", "El pedido ya no está pendiente de pago.");
  }
  if (pago?.metodo === "efectivo") {
    throw new HttpsError("failed-precondition", "El pedido ya fue confirmado con pago en efectivo.");
  }
  if (pago && !OPEN_PAGO_STATES.includes(String(pago.estado))) {
    throw new HttpsError("failed-precondition", "El pago de este pedido ya fue procesado.");
  }
  if (!(order.expiresAt instanceof Timestamp) || order.expiresAt.toMillis() <= now.toMillis()) {
    throw new HttpsError("failed-precondition", "La reserva del pedido venció. Volvé a crear el pedido.");
  }
}

export const createPaymentPreference = onCall({ secrets: [MERCADOPAGO_ACCESS_TOKEN] }, async (request) => {
  const auth = requireVerifiedAuth(request);
  const orderId = requiredString(asRecord(request.data).orderId, "El pedido es obligatorio.");
  const email = typeof auth.token.email === "string" ? auth.token.email : undefined;
  return createPreferenceForOrder({
    gateway: new MercadoPagoRestGateway(MERCADOPAGO_ACCESS_TOKEN.value()),
    uid: auth.uid,
    email,
    orderId,
    functionsBaseUrl: FUNCTIONS_BASE_URL.value(),
    useSandbox: MP_USE_SANDBOX.value(),
  });
});
