"use strict";
const test = require("node:test");
const assert = require("node:assert/strict");
const { installFakeDb, Timestamp } = require("./support/fakeFirestore.cjs");
const { seedMpOrder, payment } = require("./support/fixtures.cjs");

const db = installFakeDb();
const { applyMercadoPagoPayment } = require("../../lib/payments/processPayment.js");

test.beforeEach(() => { db.docs.clear(); seedMpOrder(db); });

const stock = () => ({ pan: db.read("stock", "stock-pan"), torta: db.read("stock", "stock-torta") });

test("APROBADO: paga la orden, crea factura y entrega, vacía el carrito y mantiene la reserva", async () => {
  const before = stock();
  const result = await applyMercadoPagoPayment(payment());
  assert.deepEqual(result, { outcome: "applied", orderId: "order1", pagoEstado: "approved", orderConfirmed: true });

  const order = db.read("pedidos", "order1");
  assert.equal(order.estado, "pagado");
  assert.equal(order.pago.estado, "approved");
  assert.equal(order.pago.mpPaymentId, "1001");
  assert.equal(order.stockReservationActive, true, "la reserva se consume al iniciar preparación");
  assert.equal(db.read("facturas", "factura-order1").estado, "pagada");
  assert.equal(db.read("facturas", "factura-order1").total, 100);
  assert.ok(db.read("entregas", "entrega-order1"));
  assert.equal(db.read("carritos", "uid1"), undefined, "el carrito se vacía en la misma transacción");
  assert.deepEqual(stock(), before);
  assert.equal(db.read("pagos_mercadopago", "1001").estado, "approved");
  assert.ok([...db.docs.values()].some((event) => event.accion === "pago.aprobado"));
});

test("IDEMPOTENCIA: la misma notificación repetida no cambia nada", async () => {
  await applyMercadoPagoPayment(payment());
  const after = db.snapshot();
  const second = await applyMercadoPagoPayment(payment());
  assert.equal(second.outcome, "duplicate");
  assert.equal(db.snapshot(), after);
});

test("IDEMPOTENCIA: dos webhooks idénticos en paralelo producen un solo efecto", async () => {
  const results = await Promise.all([applyMercadoPagoPayment(payment()), applyMercadoPagoPayment(payment())]);
  assert.deepEqual(results.map((r) => r.outcome).sort(), ["applied", "duplicate"]);
  assert.equal(db.read("pedidos", "order1").estado, "pagado");
});

test("IDEMPOTENCIA: un 'pending' atrasado tras la aprobación se ignora", async () => {
  await applyMercadoPagoPayment(payment());
  const after = db.read("pedidos", "order1");
  const stale = await applyMercadoPagoPayment(payment({ status: "in_process" }));
  assert.equal(stale.outcome, "ignored");
  assert.equal(db.read("pedidos", "order1").pago.estado, after.pago.estado);
  assert.equal(db.read("pedidos", "order1").estado, "pagado");
});

test("RECHAZADO: registra el rechazo, la orden sigue pendiente y con reserva (puede reintentar)", async () => {
  const r = await applyMercadoPagoPayment(payment({ status: "rejected", statusDetail: "cc_rejected_insufficient_amount" }));
  assert.equal(r.outcome, "applied");
  const order = db.read("pedidos", "order1");
  assert.equal(order.estado, "pendiente");
  assert.equal(order.pago.estado, "rejected");
  assert.equal(order.pago.mpStatusDetail, "cc_rejected_insufficient_amount");
  assert.equal(order.stockReservationActive, true);
  assert.equal(db.read("facturas", "factura-order1"), undefined);
  assert.ok(db.read("carritos", "uid1"), "el carrito se conserva si el pago falla");
  assert.ok([...db.docs.values()].some((event) => event.accion === "pago.rechazado"));
});

test("REINTENTO: rechazado y luego aprobado (otro payment id) confirma la orden", async () => {
  await applyMercadoPagoPayment(payment({ id: "1001", status: "rejected" }));
  const r = await applyMercadoPagoPayment(payment({ id: "1002", status: "approved" }));
  assert.equal(r.outcome, "applied");
  const order = db.read("pedidos", "order1");
  assert.equal(order.estado, "pagado");
  assert.equal(order.pago.mpPaymentId, "1002");
});

test("PENDIENTE: guarda el estado y luego se aprueba", async () => {
  const r = await applyMercadoPagoPayment(payment({ status: "pending" }));
  assert.equal(r.outcome, "ignored", "pending → pending no es transición (la orden ya estaba pending)");
  assert.equal(db.read("pedidos", "order1").estado, "pendiente");
  const approved = await applyMercadoPagoPayment(payment({ status: "approved" }));
  assert.equal(approved.orderConfirmed, true);
});

test("MONTO INCONSISTENTE: no confirma y marca revisión", async () => {
  const r = await applyMercadoPagoPayment(payment({ transactionAmount: 1 }));
  assert.equal(r.outcome, "flagged");
  const order = db.read("pedidos", "order1");
  assert.equal(order.estado, "pendiente");
  assert.equal(order.pago.requiereRevision, true);
  assert.equal(db.read("facturas", "factura-order1"), undefined);
});

test("MONEDA distinta de ARS: no confirma", async () => {
  const r = await applyMercadoPagoPayment(payment({ currencyId: "USD" }));
  assert.equal(r.outcome, "flagged");
  assert.equal(db.read("pedidos", "order1").estado, "pendiente");
});

test("PAGO TARDÍO en orden cancelada: no la resucita, la marca para reembolso", async () => {
  db.seed("pedidos", "order1", { ...db.read("pedidos", "order1"), estado: "cancelado", stockReservationActive: false });
  const r = await applyMercadoPagoPayment(payment());
  assert.equal(r.outcome, "flagged");
  const order = db.read("pedidos", "order1");
  assert.equal(order.estado, "cancelado");
  assert.equal(order.pago.estado, "approved");
  assert.equal(order.pago.motivoRevision, "pago_aprobado_en_orden_cancelada");
});

test("SEGUNDO PAGO aprobado distinto: se marca como duplicado sin pisar el primero", async () => {
  await applyMercadoPagoPayment(payment({ id: "1001" }));
  const r = await applyMercadoPagoPayment(payment({ id: "1002" }));
  assert.equal(r.outcome, "flagged");
  const order = db.read("pedidos", "order1");
  assert.equal(order.pago.mpPaymentId, "1001");
  assert.equal(order.pago.motivoRevision, "pago_duplicado:1002");
});

test("REEMBOLSO: cancela la orden, libera la reserva UNA sola vez y anula la factura", async () => {
  await applyMercadoPagoPayment(payment());
  const r = await applyMercadoPagoPayment(payment({ status: "refunded" }));
  assert.equal(r.outcome, "applied");
  const order = db.read("pedidos", "order1");
  assert.equal(order.estado, "cancelado");
  assert.equal(order.pago.estado, "refunded");
  assert.equal(order.stockReservationActive, false);
  assert.deepEqual(stock(), {
    pan: { productoId: "pan", cantidadDisponible: 10, cantidadReservada: 0, ultimaActualizacion: stock().pan.ultimaActualizacion },
    torta: { productoId: "torta", cantidadDisponible: 4, cantidadReservada: 0, ultimaActualizacion: stock().torta.ultimaActualizacion },
  });
  assert.equal(db.read("facturas", "factura-order1").estado, "anulada");

  const afterRefund = db.snapshot();
  const replay = await applyMercadoPagoPayment(payment({ status: "refunded" }));
  assert.equal(replay.outcome, "duplicate");
  assert.equal(db.snapshot(), afterRefund, "el reembolso repetido no vuelve a liberar stock");
  const charged = await applyMercadoPagoPayment(payment({ status: "charged_back" }));
  assert.equal(charged.outcome, "duplicate");
});

test("REEMBOLSO después de la entrega: solo marca revisión (el stock ya fue consumido)", async () => {
  await applyMercadoPagoPayment(payment());
  db.seed("pedidos", "order1", { ...db.read("pedidos", "order1"), estado: "entregado", stockReservationActive: false });
  const before = stock();
  await applyMercadoPagoPayment(payment({ status: "refunded" }));
  const order = db.read("pedidos", "order1");
  assert.equal(order.estado, "entregado");
  assert.equal(order.pago.motivoRevision, "reembolso_posterior_a_entrega");
  assert.deepEqual(stock(), before);
});

test("reembolso antes de la entrega reintegra una existencia ya descontada", async () => {
  const currentOrder = db.read("pedidos", "order1");
  db.seed("pedidos", "order1", {
    ...currentOrder,
    estado: "en_preparacion",
    stockReservationActive: false,
    stockConsumed: true,
    stockStatus: "descontado",
  });
  db.seed("stock", "stock-pan", {
    ...db.read("stock", "stock-pan"),
    cantidadDisponible: 8,
    cantidadReservada: 0,
  });
  await applyMercadoPagoPayment(payment());
  const refunded = await applyMercadoPagoPayment(payment({ status: "refunded" }));
  assert.equal(refunded.outcome, "applied");
  assert.equal(db.read("pedidos", "order1").estado, "cancelado");
  assert.equal(db.read("stock", "stock-pan").cantidadDisponible, 10);
  assert.equal(db.read("pedidos", "order1").stockStatus, "reintegrado");
});

test("IGNORADOS: sin external_reference, orden inexistente, orden sin pago MP, estado desconocido", async () => {
  assert.equal((await applyMercadoPagoPayment(payment({ externalReference: undefined }))).outcome, "ignored");
  assert.equal((await applyMercadoPagoPayment(payment({ externalReference: "nope" }))).outcome, "ignored");
  assert.equal((await applyMercadoPagoPayment(payment({ status: "raro" }))).outcome, "ignored");
  db.seed("pedidos", "order1", { ...db.read("pedidos", "order1"), pago: { metodo: "efectivo", estado: "pending", monto: 100, actualizadoEn: Timestamp.now() } });
  assert.equal((await applyMercadoPagoPayment(payment())).outcome, "ignored");
  assert.equal(db.read("pedidos", "order1").estado, "pendiente");
});
