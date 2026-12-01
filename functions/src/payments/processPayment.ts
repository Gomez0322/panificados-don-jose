import { Timestamp } from "firebase-admin/firestore";
import { writeAuditEvent } from "../shared/audit";
import { checkoutRefs, writeCheckoutDocs } from "../shared/checkout";
import { db } from "../shared/firebase";
import { applyStockPlan, planStockChange, StockPlan } from "../shared/stock";
import { canTransitionOrder, normalizeOrderState } from "../shared/order_state";
import { canTransitionPago, isPagoEstado, mapMercadoPagoStatus, PagoEstado } from "./state";
import { GatewayPayment } from "./types";

export const PAYMENT_LOG_COLLECTION = "pagos_mercadopago";
const EXPECTED_CURRENCY = "ARS";
export type ApplyOutcome =
  | { outcome: "applied"; orderId: string; pagoEstado: PagoEstado; orderConfirmed: boolean }
  | { outcome: "duplicate"; orderId: string }
  | { outcome: "flagged"; orderId: string; reason: string }
  | { outcome: "ignored"; reason: string; orderId?: string };

type PagoData = { [key: string]: unknown } & { metodo?: string; estado?: string; mpPaymentId?: string };

/**
 * Aplica el estado REAL de un pago de Mercado Pago (ya consultado a la API) a
 * la orden. Es idempotente: una notificación repetida no vuelve a producir
 * efectos (ni stock, ni factura, ni cambios de estado). Toda la decisión y las
 * escrituras ocurren dentro de una única transacción.
 */
export async function applyMercadoPagoPayment(
  payment: GatewayPayment,
  now: Timestamp = Timestamp.now(),
): Promise<ApplyOutcome> {
  const orderId = payment.externalReference?.trim();
  if (!orderId) return { outcome: "ignored", reason: "sin_external_reference" };
  const target = mapMercadoPagoStatus(payment.status);
  if (!target) return { outcome: "ignored", reason: "estado_desconocido", orderId };

  const paymentLogRef = db.collection(PAYMENT_LOG_COLLECTION).doc(payment.id);

  return db.runTransaction(async (transaction): Promise<ApplyOutcome> => {
    // ---- 1. Lecturas (Firestore exige todas las lecturas antes de escribir) ----
    const refs = checkoutRefs(orderId, undefined);
    const [orderSnap, logSnap, invoiceSnap, deliverySnap] = await Promise.all([
      transaction.get(refs.order),
      transaction.get(paymentLogRef),
      transaction.get(refs.invoice),
      transaction.get(refs.delivery),
    ]);
    if (!orderSnap.exists) return { outcome: "ignored", reason: "orden_inexistente", orderId };
    const order = orderSnap.data()!;
    const pago = (order.pago ?? null) as PagoData | null;
    if (pago?.metodo !== "mercadopago") {
      return { outcome: "ignored", reason: "orden_sin_pago_mercadopago", orderId };
    }
    if (logSnap.exists && logSnap.data()?.estado === target) {
      return { outcome: "duplicate", orderId };
    }

    const current = isPagoEstado(pago.estado) ? pago.estado : null;
    const logEntry = {
      orderId,
      estado: target,
      mpStatus: payment.status,
      monto: payment.transactionAmount,
      actualizadoEn: now,
    };

    // ---- 2. Decisión ----
    // Otro pago distinto cuando ya hay uno aprobado: nunca se pisa el aprobado.
    if (current === "approved" && pago.mpPaymentId !== payment.id) {
      transaction.set(paymentLogRef, logEntry);
      if (target !== "approved") return { outcome: "ignored", reason: "pago_secundario", orderId };
      transaction.update(refs.order, {
        pago: flag(pago, now, `pago_duplicado:${payment.id}`),
      });
      writeAuditEvent(transaction, {
        timestamp: now,
        actorUid: "system:mercadopago",
        accion: "pago.duplicado",
        entidadId: orderId,
        detalle: { paymentId: payment.id, estado: target },
      });
      return { outcome: "flagged", orderId, reason: "pago_duplicado" };
    }
    if (!canTransitionPago(current, target) || current === target) {
      transaction.set(paymentLogRef, logEntry);
      if (target === "rejected" && current === target) {
        writeAuditEvent(transaction, {
          timestamp: now,
          actorUid: "system:mercadopago",
          accion: "pago.rechazado",
          entidadId: orderId,
          detalle: {
            paymentId: payment.id,
            monto: payment.transactionAmount,
            moneda: payment.currencyId,
            ...(payment.statusDetail ? { motivo: payment.statusDetail } : {}),
          },
        });
      }
      return { outcome: "ignored", reason: "transicion_no_aplicable", orderId };
    }

    const nextPago: PagoData = {
      ...pago,
      estado: target,
      mpPaymentId: payment.id,
      mpStatus: payment.status,
      ...(payment.statusDetail ? { mpStatusDetail: payment.statusDetail } : {}),
      actualizadoEn: now,
    };

    // ---- 3. Efectos según el estado destino ----
    if (target === "approved") {
      const amountOk =
        Math.round(payment.transactionAmount * 100) === Math.round(Number(order.total) * 100) &&
        payment.currencyId === EXPECTED_CURRENCY;
      if (!amountOk) {
        transaction.set(paymentLogRef, { ...logEntry, estado: "pending", inconsistente: true });
        transaction.update(refs.order, { pago: flag(pago, now, "monto_o_moneda_inconsistente") });
        writeAuditEvent(transaction, {
          timestamp: now,
          actorUid: "system:mercadopago",
          accion: "pago.aprobado_requiere_revision",
          entidadId: orderId,
          detalle: {
            paymentId: payment.id,
            monto: payment.transactionAmount,
            moneda: payment.currencyId,
            motivo: "monto_o_moneda_inconsistente",
          },
        });
        return { outcome: "flagged", orderId, reason: "monto_o_moneda_inconsistente" };
      }
      if (canTransitionOrder(order.estado, "pagado") && order.stockReservationActive === true) {
        const authUid = typeof order.authUid === "string" ? order.authUid : undefined;
        transaction.set(paymentLogRef, logEntry);
        transaction.update(refs.order, { estado: "pagado", pago: nextPago });
        writeCheckoutDocs({
          transaction,
          orderId,
          order,
          clientId: String(order.clienteId),
          methodId: "mercadopago",
          invoiceState: "pagada",
          now,
          invoiceExists: invoiceSnap.exists,
          deliveryExists: deliverySnap.exists,
          authUid,
        });
        writeAuditEvent(transaction, {
          timestamp: now,
          actorUid: "system:mercadopago",
          accion: "pago.aprobado",
          entidadId: orderId,
          detalle: { paymentId: payment.id, monto: payment.transactionAmount, moneda: payment.currencyId },
        });
        writeAuditEvent(transaction, {
          timestamp: now,
          actorUid: "system:mercadopago",
          accion: "pedido.estado_cambiado",
          entidadId: orderId,
          detalle: { estadoAnterior: normalizeOrderState(order.estado), estadoNuevo: "pagado" },
        });
        return { outcome: "applied", orderId, pagoEstado: target, orderConfirmed: true };
      }
      // Orden ya cancelada/expirada (pago tardío) o en otro estado avanzado.
      transaction.set(paymentLogRef, logEntry);
      if (normalizeOrderState(order.estado) === "cancelado") {
        transaction.update(refs.order, {
          pago: flag(nextPago, now, "pago_aprobado_en_orden_cancelada"),
        });
        writeAuditEvent(transaction, {
          timestamp: now,
          actorUid: "system:mercadopago",
          accion: "pago.aprobado_requiere_revision",
          entidadId: orderId,
          detalle: { paymentId: payment.id, motivo: "pago_aprobado_en_orden_cancelada" },
        });
        return { outcome: "flagged", orderId, reason: "pago_aprobado_en_orden_cancelada" };
      }
      transaction.update(refs.order, { pago: nextPago });
      writeAuditEvent(transaction, {
        timestamp: now,
        actorUid: "system:mercadopago",
        accion: "pago.aprobado",
        entidadId: orderId,
        detalle: { paymentId: payment.id, monto: payment.transactionAmount, moneda: payment.currencyId },
      });
      return { outcome: "applied", orderId, pagoEstado: target, orderConfirmed: false };
    }

    if (target === "refunded") {
      let plan: StockPlan | null = null;
      const currentOrderState = normalizeOrderState(order.estado);
      const cancelOrder = currentOrderState !== null &&
        currentOrderState !== "entregado" &&
        currentOrderState !== "cancelado" &&
        (order.stockReservationActive === true || order.stockConsumed === true);
      const stockMode = order.stockConsumed === true ? "restore" : "release";
      if (cancelOrder) plan = await planStockChange(transaction, orderId, stockMode);

      transaction.set(paymentLogRef, logEntry);
      if (plan) applyStockPlan(transaction, plan, now);
      if (invoiceSnap.exists) transaction.update(refs.invoice, { estado: "anulada" });
      if (cancelOrder) {
        transaction.update(refs.order, {
          estado: "cancelado",
          stockReservationActive: false,
          stockConsumed: false,
          stockStatus: stockMode === "restore" ? "reintegrado" : "reserva_liberada",
          motivoCancelacion: "pago_reembolsado",
          fechaCancelacion: now,
          pago: nextPago,
        });
      } else {
        transaction.update(refs.order, {
          pago: order.estado === "entregado" ? flag(nextPago, now, "reembolso_posterior_a_entrega") : nextPago,
        });
      }
      writeAuditEvent(transaction, {
        timestamp: now,
        actorUid: "system:mercadopago",
        accion: "pago.reembolsado",
        entidadId: orderId,
        detalle: { paymentId: payment.id, monto: payment.transactionAmount },
      });
      if (cancelOrder) {
        writeAuditEvent(transaction, {
          timestamp: now,
          actorUid: "system:mercadopago",
          accion: "pedido.estado_cambiado",
          entidadId: orderId,
          detalle: {
            estadoAnterior: currentOrderState,
            estadoNuevo: "cancelado",
            motivo: "pago_reembolsado",
          },
        });
      }
      if (plan) {
        writeAuditEvent(transaction, {
          timestamp: now,
          actorUid: "system:mercadopago",
          accion: `stock.${stockMode === "restore" ? "reintegrado" : "reserva_liberada"}`,
          entidadId: orderId,
          detalle: {
            productos: plan.updates.map((update) => ({
              productoId: update.productId,
              cantidad: update.quantity,
              disponibleAnterior: update.previousAvailable,
              disponibleNuevo: update.available,
              reservadoAnterior: update.previousReserved,
              reservadoNuevo: update.reserved,
            })),
          },
        });
      }
      return { outcome: "applied", orderId, pagoEstado: target, orderConfirmed: false };
    }

    // pending / rejected / cancelled: solo se registra el estado del intento.
    // La orden sigue pendiente (el usuario puede reintentar) hasta que venza la reserva.
    transaction.set(paymentLogRef, logEntry);
    transaction.update(refs.order, { pago: nextPago });
    writeAuditEvent(transaction, {
      timestamp: now,
      actorUid: "system:mercadopago",
      accion: target === "rejected" ? "pago.rechazado" : `pago.${target}`,
      entidadId: orderId,
      detalle: {
        paymentId: payment.id,
        monto: payment.transactionAmount,
        moneda: payment.currencyId,
        ...(payment.statusDetail ? { motivo: payment.statusDetail } : {}),
      },
    });
    return { outcome: "applied", orderId, pagoEstado: target, orderConfirmed: false };
  });
}

function flag(pago: PagoData, now: Timestamp, reason: string): PagoData {
  return { ...pago, requiereRevision: true, motivoRevision: reason, actualizadoEn: now };
}
