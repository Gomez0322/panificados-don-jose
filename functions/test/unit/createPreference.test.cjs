"use strict";
const test = require("node:test");
const assert = require("node:assert/strict");
const { installFakeDb, Timestamp } = require("./support/fakeFirestore.cjs");
const { seedMpOrder, MIN } = require("./support/fixtures.cjs");

const db = installFakeDb();
const { createPreferenceForOrder } = require("../../lib/payments/createPreference.js");

class FakeGateway {
  constructor() { this.requests = []; }
  async createPreference(request) {
    this.requests.push(request);
    return { id: "pref-new", initPoint: "https://mp.test/init", sandboxInitPoint: "https://sandbox.mp.test/init" };
  }
  async getPayment() { return null; }
}
const params = (gateway, extra = {}) => ({ gateway, uid: "uid1", email: "ana@gmail.com", orderId: "order1",
  functionsBaseUrl: "https://fn.example.com/", useSandbox: false, ...extra });

// Orden recién creada por createOrder: todavía sin pago asociado.
test.beforeEach(() => { db.docs.clear(); seedMpOrder(db, { pago: null, metodoPagoId: null }); });

test("arma la preferencia con montos de Firestore, external_reference, back_urls y notification_url", async () => {
  const gw = new FakeGateway();
  const result = await createPreferenceForOrder(params(gw));
  assert.deepEqual(result, { preferenceId: "pref-new", checkoutUrl: "https://mp.test/init" });

  const req = gw.requests[0];
  assert.equal(req.externalReference, "order1");
  assert.deepEqual(req.items.map((i) => [i.id, i.title, i.quantity, i.unitPrice, i.currencyId]),
    [["pan", "Pan de masa madre", 2, 30, "ARS"], ["torta", "Torta de chocolate", 1, 40, "ARS"]]);
  assert.equal(req.notificationUrl, "https://fn.example.com/mercadoPagoWebhook");
  assert.equal(req.backUrls.success, "https://fn.example.com/checkoutReturn?result=success&orderId=order1");
  assert.equal(req.backUrls.failure, "https://fn.example.com/checkoutReturn?result=failure&orderId=order1");
  assert.equal(req.backUrls.pending, "https://fn.example.com/checkoutReturn?result=pending&orderId=order1");
  assert.equal(req.idempotencyKey, "pref-order1");
  assert.equal(req.payerEmail, "ana@gmail.com");

  const order = db.read("pedidos", "order1");
  assert.equal(order.metodoPagoId, "mercadopago");
  assert.equal(order.pago.estado, "pending");
  assert.equal(order.pago.monto, 100);
  assert.equal(order.pago.preferenceId, "pref-new");
  assert.equal(order.estado, "pendiente");
});

test("la preferencia vence junto con la reserva de stock", async () => {
  const gw = new FakeGateway();
  const expiresAt = db.read("pedidos", "order1").expiresAt;
  await createPreferenceForOrder(params(gw));
  assert.equal(gw.requests[0].expirationDateTo, expiresAt.toDate().toISOString());
});

test("usa sandbox_init_point cuando MP_USE_SANDBOX está activo", async () => {
  const r = await createPreferenceForOrder(params(new FakeGateway(), { useSandbox: true }));
  assert.equal(r.checkoutUrl, "https://sandbox.mp.test/init");
});

test("es idempotente: reintentar reutiliza la preferencia sin llamar de nuevo a Mercado Pago", async () => {
  const gw = new FakeGateway();
  const first = await createPreferenceForOrder(params(gw));
  const second = await createPreferenceForOrder(params(gw));
  assert.deepEqual(second, first);
  assert.equal(gw.requests.length, 1);
});

test("dos llamadas simultáneas terminan con una sola preferencia guardada", async () => {
  const gw = new FakeGateway();
  const [a, b] = await Promise.all([createPreferenceForOrder(params(gw)), createPreferenceForOrder(params(gw))]);
  assert.equal(a.preferenceId, b.preferenceId);
  assert.equal(db.read("pedidos", "order1").pago.preferenceId, "pref-new");
});

test("rechaza órdenes ajenas, vencidas, ya pagadas o en efectivo", async () => {
  const gw = new FakeGateway();
  await assert.rejects(createPreferenceForOrder(params(gw, { uid: "intruso" })), { code: "permission-denied" });
  db.seed("user_access", "uid2", { clientId: "client2" });
  await assert.rejects(createPreferenceForOrder(params(gw, { uid: "uid2" })), { code: "permission-denied" });

  db.seed("pedidos", "order1", { ...db.read("pedidos", "order1"), expiresAt: Timestamp.fromMillis(Date.now() - MIN) });
  await assert.rejects(createPreferenceForOrder(params(gw)), { code: "failed-precondition" });

  db.seed("pedidos", "order1", { ...db.read("pedidos", "order1"), expiresAt: Timestamp.fromMillis(Date.now() + MIN),
    pago: { metodo: "mercadopago", estado: "approved", monto: 100, actualizadoEn: Timestamp.now() } });
  await assert.rejects(createPreferenceForOrder(params(gw)), { code: "failed-precondition" });

  db.seed("pedidos", "order1", { ...db.read("pedidos", "order1"),
    pago: { metodo: "efectivo", estado: "pending", monto: 100, actualizadoEn: Timestamp.now() } });
  await assert.rejects(createPreferenceForOrder(params(gw)), { code: "failed-precondition" });
  assert.equal(gw.requests.length, 0);
});

test("rechaza si el total guardado no coincide con las líneas (nunca confía en un total alterado)", async () => {
  db.seed("pedidos", "order1", { ...db.read("pedidos", "order1"), total: 1 });
  const gw = new FakeGateway();
  await assert.rejects(createPreferenceForOrder(params(gw)), { code: "failed-precondition" });
  assert.equal(gw.requests.length, 0);
});
