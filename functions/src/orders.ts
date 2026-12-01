import { Timestamp } from "firebase-admin/firestore";
import { HttpsError, onCall } from "firebase-functions/v2/https";
import { onSchedule } from "firebase-functions/v2/scheduler";
import { writeCheckoutDocs } from "./shared/checkout";
import { writeAuditEvent } from "./shared/audit";
import { db } from "./shared/firebase";
import {
  asRecord,
  createAddressSnapshot,
  hashValue,
  parseOrderItems,
  readNumber,
  readString,
  requireAdmin,
  requiredIdempotencyKey,
  requiredString,
  requireVerifiedAuth,
} from "./shared/helpers";
import {
  canTransitionOrder,
  isOrderStatus,
  normalizeOrderState,
} from "./shared/order_state";
import {
  applyStockPlan,
  planStockChange,
  RESERVATION_TTL_MS,
  StockPlan,
} from "./shared/stock";

const EXPIRATION_PAGE_SIZE = 100;

export const createOrder = onCall(async (request) => {
  const auth = requireVerifiedAuth(request);
  const data = asRecord(request.data);
  const addressId = requiredString(data.addressId, "La dirección es obligatoria.");
  const idempotencyKey = requiredIdempotencyKey(data.idempotencyKey);
  const items = parseOrderItems(data.items);
  const orderReference = db.collection("pedidos").doc();
  const addressReference = db.collection("direcciones").doc(addressId);
  const idempotencyReference = db
    .collection("_order_requests")
    .doc(`${auth.uid}-${hashValue(idempotencyKey)}`);
  const payloadHash = hashValue(JSON.stringify({ addressId, items }));

  const order = await db.runTransaction(async (transaction) => {
    const idempotencySnapshot = await transaction.get(idempotencyReference);
    if (idempotencySnapshot.exists) {
      const requestRecord = idempotencySnapshot.data()!;
      if (
        requestRecord.uid !== auth.uid ||
        requestRecord.payloadHash !== payloadHash
      ) {
        throw new HttpsError(
          "failed-precondition",
          "La clave de idempotencia ya se utilizó con otros datos.",
        );
      }
      const existingOrderId = readString(requestRecord.orderId);
      if (!existingOrderId) {
        throw new HttpsError("internal", "La solicitud idempotente no tiene pedido asociado.");
      }
      const existingOrderSnapshot = await transaction.get(
        db.collection("pedidos").doc(existingOrderId),
      );
      if (
        !existingOrderSnapshot.exists ||
        existingOrderSnapshot.data()?.clienteId !== requestRecord.clientId
      ) {
        throw new HttpsError("internal", "No se encontró el pedido de la solicitud idempotente.");
      }
      return {
        id: existingOrderId,
        total: readNumber(existingOrderSnapshot.data()?.total),
      };
    }

    const accessSnapshot = await transaction.get(
      db.collection("user_access").doc(auth.uid),
    );
    const clientId = readString(accessSnapshot.data()?.clientId);
    if (!clientId) {
      throw new HttpsError("failed-precondition", "La cuenta no tiene un perfil de cliente.");
    }

    const addressSnapshot = await transaction.get(addressReference);
    const address = addressSnapshot.data();
    if (
      !address ||
      address.clienteId !== clientId ||
      !readString(address.calle) ||
      !readString(address.ciudad)
    ) {
      throw new HttpsError("permission-denied", "La dirección no pertenece a esta cuenta.");
    }

    const productSnapshots = await Promise.all(
      items.map((item) =>
        transaction.get(db.collection("productos").doc(item.productId)),
      ),
    );
    const stockSnapshots = await Promise.all(
      items.map((item) =>
        transaction.get(
          db.collection("stock").where("productoId", "==", item.productId).limit(2),
        ),
      ),
    );

    const pricedItems = items.map((item, index) => {
      const product = productSnapshots[index].data();
      const stock = stockSnapshots[index];
      if (!product || product.activo !== true) {
        throw new HttpsError("failed-precondition", "Un producto ya no está disponible.");
      }
      if (stock.size !== 1) {
        throw new HttpsError("failed-precondition", "No se pudo validar el stock del producto.");
      }

      const stockData = stock.docs[0].data();
      const available = readNumber(stockData.cantidadDisponible);
      const reserved = readNumber(stockData.cantidadReservada, 0);
      const price = readNumber(product.precio);
      if (
        !Number.isInteger(available) ||
        available < 0 ||
        !Number.isInteger(reserved) ||
        reserved < 0 ||
        reserved > available ||
        price < 0
      ) {
        throw new HttpsError("failed-precondition", "El precio o stock del producto no es válido.");
      }
      if (item.quantity > available - reserved) {
        throw new HttpsError("failed-precondition", "No hay stock suficiente.");
      }

      return {
        ...item,
        stockReference: stock.docs[0].ref,
        available,
        reserved,
        priceCents: Math.round(price * 100),
      };
    });

    const totalCents = pricedItems.reduce(
      (total, item) => total + item.priceCents * item.quantity,
      0,
    );
    if (!Number.isSafeInteger(totalCents) || totalCents <= 0) {
      throw new HttpsError("invalid-argument", "El total del pedido no es válido.");
    }

    const createdAt = Timestamp.now();
    const expiresAt = Timestamp.fromMillis(
      createdAt.toMillis() + RESERVATION_TTL_MS,
    );
    const addressSnapshotData = createAddressSnapshot(address);
    transaction.create(orderReference, {
      clienteId: clientId,
      authUid: auth.uid,
      fecha: createdAt,
      estado: "pendiente_pago",
      pago: null,
      total: totalCents / 100,
      direccionId: addressId,
      direccionSnapshot: addressSnapshotData,
      metodoPagoId: null,
      stockReservationActive: true,
      stockConsumed: false,
      stockStatus: "reservado",
      expiresAt,
    });

    const stockItems: Array<{ productoId: string; cantidad: number }> = [];
    for (const [index, item] of pricedItems.entries()) {
      const detailReference = db
        .collection("detalles_pedido")
        .doc(`${orderReference.id}-detalle-${index}`);
      const lineTotal = (item.priceCents * item.quantity) / 100;
      transaction.create(detailReference, {
        clienteId: clientId,
        fecha: createdAt,
        pedidoId: orderReference.id,
        productoId: item.productId,
        cantidad: item.quantity,
        precioUnitario: item.priceCents / 100,
        estado: "pendiente",
        total: lineTotal,
        direccionId: addressId,
        metodoPagoId: null,
      });
      transaction.update(item.stockReference, {
        cantidadReservada: item.reserved + item.quantity,
        ultimaActualizacion: createdAt,
      });
      stockItems.push({ productoId: item.productId, cantidad: item.quantity });
    }
    writeAuditEvent(transaction, {
      timestamp: createdAt,
      actorUid: auth.uid,
      accion: "pedido.creado",
      entidadId: orderReference.id,
      detalle: {
        estado: "pendiente_pago",
        stock: stockItems,
        total: totalCents / 100,
      },
    });
    writeAuditEvent(transaction, {
      timestamp: createdAt,
      actorUid: auth.uid,
      accion: "stock.reservado",
      entidadId: orderReference.id,
      detalle: { productos: stockItems },
    });
    transaction.create(idempotencyReference, {
      uid: auth.uid,
      clientId,
      payloadHash,
      orderId: orderReference.id,
      createdAt,
    });

    return { id: orderReference.id, total: totalCents / 100 };
  });

  return order;
});

/** Pago en efectivo: confirma el checkout sin pasarela. */
export const finalizeCheckout = onCall(async (request) => {
  const auth = requireVerifiedAuth(request);
  const data = asRecord(request.data);
  const orderId = requiredString(data.orderId, "El pedido es obligatorio.");
  const methodId = requiredString(data.methodId, "El método de pago es obligatorio.");
  const orderReference = db.collection("pedidos").doc(orderId);
  const invoiceReference = db.collection("facturas").doc(`factura-${orderId}`);
  const deliveryReference = db.collection("entregas").doc(`entrega-${orderId}`);
  const methodReference = db.collection("metodos_pago").doc(methodId);

  return db.runTransaction(async (transaction) => {
    const [accessSnapshot, orderSnapshot, methodSnapshot, invoiceSnapshot, deliverySnapshot] =
      await Promise.all([
        transaction.get(db.collection("user_access").doc(auth.uid)),
        transaction.get(orderReference),
        transaction.get(methodReference),
        transaction.get(invoiceReference),
        transaction.get(deliveryReference),
      ]);
    const clientId = readString(accessSnapshot.data()?.clientId);
    if (!clientId || !orderSnapshot.exists || orderSnapshot.data()?.clienteId !== clientId) {
      throw new HttpsError("permission-denied", "El pedido no pertenece a esta cuenta.");
    }
    const order = orderSnapshot.data()!;
    if (methodSnapshot.data()?.activo !== true || methodSnapshot.data()?.tipo !== "efectivo") {
      throw new HttpsError("failed-precondition", "El método de pago no está habilitado para este pedido.");
    }

    if (invoiceSnapshot.exists || deliverySnapshot.exists) {
      if (invoiceSnapshot.exists && deliverySnapshot.exists && order.metodoPagoId === methodId) {
        return { invoiceId: invoiceReference.id, paymentStatus: "pending" };
      }
      throw new HttpsError("failed-precondition", "El pedido ya tiene datos de checkout inconsistentes.");
    }
    if (normalizeOrderState(order.estado) !== "pendiente_pago" || order.metodoPagoId != null) {
      throw new HttpsError("failed-precondition", "El pedido ya fue procesado.");
    }
    if (order.expiresAt instanceof Timestamp && order.expiresAt.toMillis() <= Date.now()) {
      throw new HttpsError("failed-precondition", "La reserva del pedido venció. Volvé a crear el pedido.");
    }
    requiredString(order.direccionId, "El pedido no tiene dirección.");

    const now = Timestamp.now();
    transaction.update(orderReference, {
      metodoPagoId: methodId,
      pago: { metodo: "efectivo", estado: "pending", monto: readNumber(order.total), actualizadoEn: now },
    });
    writeCheckoutDocs({
      transaction,
      orderId,
      order,
      clientId,
      methodId,
      invoiceState: "pendiente",
      now,
      invoiceExists: false,
      deliveryExists: false,
      authUid: auth.uid,
    });
    return { invoiceId: invoiceReference.id, paymentStatus: "pending" };
  });
});

export const updateOrderStatus = onCall(async (request) => {
  const auth = requireAdmin(request);
  const data = asRecord(request.data);
  const orderId = requiredString(data.orderId, "El pedido es obligatorio.");
  const requestedStatus = requiredString(data.status, "El estado es obligatorio.");
  if (!isOrderStatus(requestedStatus)) {
    throw new HttpsError("invalid-argument", "El estado del pedido no es válido.");
  }
  const status = normalizeOrderState(requestedStatus)!;

  const orderReference = db.collection("pedidos").doc(orderId);
  await db.runTransaction(async (transaction) => {
    const orderSnapshot = await transaction.get(orderReference);
    if (!orderSnapshot.exists) throw new HttpsError("not-found", "No se encontró el pedido.");
    const order = orderSnapshot.data()!;
    const previousStatus = normalizeOrderState(order.estado);
    if (previousStatus === status) return;
    if (!previousStatus || !canTransitionOrder(previousStatus, status)) {
      throw new HttpsError(
        "failed-precondition",
        `No se permite pasar de ${String(order.estado)} a ${status}.`,
      );
    }
    if (
      status === "entregado" &&
      order.stockReservationActive !== true &&
      order.stockConsumed !== true
    ) {
      throw new HttpsError("failed-precondition", "No se puede entregar un pedido sin stock reservado o descontado.");
    }
    const pago = order.pago as { metodo?: string; estado?: string } | null | undefined;
    if (status === "pagado" && pago?.metodo === "mercadopago" && pago.estado !== "approved") {
      throw new HttpsError("failed-precondition", "El pago de Mercado Pago aún no fue aprobado.");
    }

    let stockPlan: StockPlan | null = null;
    let stockMode: "consume" | "release" | "restore" | null = null;
    if (
      (status === "en_preparacion" ||
        (status === "entregado" && order.stockReservationActive === true)) &&
      order.stockReservationActive === true
    ) {
      stockMode = "consume";
      stockPlan = await planStockChange(transaction, orderId, stockMode);
    } else if (status === "cancelado" && order.stockConsumed === true) {
      stockMode = "restore";
      stockPlan = await planStockChange(transaction, orderId, stockMode);
    } else if (status === "cancelado" && order.stockReservationActive === true) {
      stockMode = "release";
      stockPlan = await planStockChange(transaction, orderId, stockMode);
    }
    if (
      status === "en_preparacion" &&
      order.stockReservationActive !== true &&
      order.stockConsumed !== true
    ) {
      throw new HttpsError("failed-precondition", "El pedido no tiene stock reservado para preparar.");
    }

    const now = Timestamp.now();
    if (stockPlan) applyStockPlan(transaction, stockPlan, now);
    transaction.update(orderReference, {
      estado: status,
      ...(stockMode === "consume"
        ? { stockReservationActive: false, stockConsumed: true, stockStatus: "descontado" }
        : stockMode === "release"
          ? { stockReservationActive: false, stockConsumed: false, stockStatus: "reserva_liberada" }
          : stockMode === "restore"
            ? { stockReservationActive: false, stockConsumed: false, stockStatus: "reintegrado" }
            : {}),
      ...(status === "cancelado" ? { motivoCancelacion: "administrador" } : {}),
      // Cancelar una orden ya cobrada por Mercado Pago exige reembolsar manualmente.
      ...(status === "cancelado" && pago?.estado === "approved"
        ? { pago: { ...order.pago, requiereRevision: true, motivoRevision: "cancelado_por_admin_con_pago_aprobado" } }
        : {}),
    });
    writeAuditEvent(transaction, {
      timestamp: now,
      actorUid: auth.uid,
      accion: "pedido.estado_cambiado",
      entidadId: orderId,
      detalle: { estadoAnterior: previousStatus, estadoNuevo: status },
    });
    if (stockPlan && stockMode) {
      writeAuditEvent(transaction, {
        timestamp: now,
        actorUid: auth.uid,
        accion: `stock.${stockMode === "consume" ? "descontado" : stockMode === "restore" ? "reintegrado" : "reserva_liberada"}`,
        entidadId: orderId,
        detalle: {
          productos: stockPlan.updates.map((update) => ({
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
  });

  return { orderId, status };
});

export const expireOrderReservation = onCall(async (request) => {
  const auth = requireVerifiedAuth(request);
  const data = asRecord(request.data);
  const orderId = requiredString(data.orderId, "El pedido es obligatorio.");
  return expireReservation(orderId, Timestamp.now(), auth.uid);
});

/** Libera reservas de pedidos sin pago: sin método elegido, o Mercado Pago sin aprobar. */
export const expirePendingOrderReservations = onSchedule("every 5 minutes", async () => {
  const now = Timestamp.now();
  for (const state of ["pendiente_pago", "pendiente"]) {
    const base = () =>
      db.collection("pedidos").where("estado", "==", state).where("stockReservationActive", "==", true);
    const queries: Array<() => FirebaseFirestore.Query> = [
      () => base().where("metodoPagoId", "==", null).where("expiresAt", "<=", now).orderBy("expiresAt"),
      () => base().where("pago.metodo", "==", "mercadopago").where("expiresAt", "<=", now).orderBy("expiresAt"),
    ];
    for (const buildQuery of queries) {
      let page = await buildQuery().limit(EXPIRATION_PAGE_SIZE).get();
      while (!page.empty) {
        for (let index = 0; index < page.docs.length; index += 10) {
          await Promise.all(page.docs.slice(index, index + 10).map((order) => expireReservation(order.id, now)));
        }
        if (page.size < EXPIRATION_PAGE_SIZE) break;
        page = await buildQuery().startAfter(page.docs[page.docs.length - 1]).limit(EXPIRATION_PAGE_SIZE).get();
      }
    }
  }
});

export async function expireReservation(
  orderId: string,
  now: Timestamp,
  expectedUid?: string,
): Promise<{ expired: boolean }> {
  const orderReference = db.collection("pedidos").doc(orderId);
  return db.runTransaction(async (transaction) => {
    const orderSnapshot = await transaction.get(orderReference);
    if (!orderSnapshot.exists) {
      if (expectedUid) throw new HttpsError("not-found", "No se encontró el pedido.");
      return { expired: false };
    }
    const order = orderSnapshot.data()!;

    if (expectedUid) {
      const accessSnapshot = await transaction.get(db.collection("user_access").doc(expectedUid));
      const clientId = readString(accessSnapshot.data()?.clientId);
      if (!clientId || order.clienteId !== clientId) {
        throw new HttpsError("permission-denied", "El pedido no pertenece a esta cuenta.");
      }
    }

    const pago = order.pago as { metodo?: string; estado?: string } | null | undefined;
    const unpaidMercadoPago =
      pago?.metodo === "mercadopago" && pago.estado !== "approved" && pago.estado !== "refunded";
    if (
      normalizeOrderState(order.estado) !== "pendiente_pago" ||
      (order.metodoPagoId != null && !unpaidMercadoPago) ||
      order.stockReservationActive !== true ||
      !(order.expiresAt instanceof Timestamp) ||
      order.expiresAt.toMillis() > now.toMillis()
    ) {
      return { expired: false };
    }

    const plan = await planStockChange(transaction, orderId, "release");
    applyStockPlan(transaction, plan, now);
    transaction.update(orderReference, {
      estado: "cancelado",
      stockReservationActive: false,
      stockConsumed: false,
      stockStatus: "reserva_liberada",
      motivoCancelacion: "reserva_expirada",
      fechaCancelacion: now,
      ...(pago ? { pago: { ...order.pago, estado: pago.estado === "approved" ? "approved" : "cancelled", actualizadoEn: now } } : {}),
    });
    const actorUid = expectedUid ?? "system:reservation-expiry";
    writeAuditEvent(transaction, {
      timestamp: now,
      actorUid,
      accion: "pedido.estado_cambiado",
      entidadId: orderId,
      detalle: { estadoAnterior: normalizeOrderState(order.estado), estadoNuevo: "cancelado", motivo: "reserva_expirada" },
    });
    writeAuditEvent(transaction, {
      timestamp: now,
      actorUid,
      accion: "stock.reserva_liberada",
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
    return { expired: true };
  });
}
