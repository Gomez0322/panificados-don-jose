import { Timestamp } from "firebase-admin/firestore";
import { db } from "./firebase";

export const DELIVERY_ESTIMATE_MS = 2 * 60 * 60 * 1000;

export function checkoutRefs(orderId: string, authUid: string | undefined) {
  return {
    order: db.collection("pedidos").doc(orderId),
    invoice: db.collection("facturas").doc(`factura-${orderId}`),
    delivery: db.collection("entregas").doc(`entrega-${orderId}`),
    cart: authUid ? db.collection("carritos").doc(authUid) : null,
  };
}

interface CheckoutDocsInput {
  transaction: FirebaseFirestore.Transaction;
  orderId: string;
  order: FirebaseFirestore.DocumentData;
  clientId: string;
  methodId: string;
  invoiceState: "pendiente" | "pagada";
  now: Timestamp;
  invoiceExists: boolean;
  deliveryExists: boolean;
  authUid: string | undefined;
}

/**
 * Crea (o actualiza) factura y entrega y vacía el carrito del dueño. Se llama
 * dentro de la transacción que confirma la orden, de modo que "confirmar" y
 * "vaciar carrito" son atómicos. No hace lecturas: el llamador ya las hizo.
 */
export function writeCheckoutDocs(input: CheckoutDocsInput): void {
  const { transaction, orderId, order, clientId, methodId, invoiceState, now } = input;
  const refs = checkoutRefs(orderId, input.authUid);
  const total = typeof order.total === "number" ? order.total : 0;

  if (input.invoiceExists) {
    transaction.update(refs.invoice, { estado: invoiceState, metodoPagoId: methodId });
  } else {
    transaction.create(refs.invoice, {
      clienteId: clientId,
      fecha: now,
      subtotal: total,
      impuestos: 0,
      descuento: 0,
      total,
      estado: invoiceState,
      metodoPagoId: methodId,
    });
  }
  if (!input.deliveryExists) {
    transaction.create(refs.delivery, {
      pedidoId: orderId,
      direccionId: order.direccionId,
      direccionSnapshot: order.direccionSnapshot ?? null,
      estado: "pendiente",
      fechaEstimada: Timestamp.fromMillis(now.toMillis() + DELIVERY_ESTIMATE_MS),
    });
  }
  if (refs.cart) transaction.delete(refs.cart);
}
