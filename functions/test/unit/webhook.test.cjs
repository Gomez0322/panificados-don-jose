"use strict";
const test = require("node:test");
const assert = require("node:assert/strict");
const { createHmac } = require("node:crypto");
const { installFakeDb } = require("./support/fakeFirestore.cjs");
const { seedMpOrder, payment } = require("./support/fixtures.cjs");

const db = installFakeDb();
const { handleMercadoPagoWebhook, buildReturnDeepLink, renderReturnPage } = require("../../lib/payments/webhook.js");

const SECRET = "whsec";
const sign = (id, requestId, ts = "1700000000000") =>
  `ts=${ts},v1=${createHmac("sha256", SECRET).update(`id:${id};request-id:${requestId};ts:${ts};`).digest("hex")}`;

function makeReq({ method = "POST", query = {}, body = {}, headers = {} } = {}) {
  const lower = Object.fromEntries(Object.entries(headers).map(([k, v]) => [k.toLowerCase(), v]));
  return { method, query, body, header: (n) => lower[n.toLowerCase()] };
}
function makeRes() {
  const res = { code: 200, body: undefined,
    status(c) { res.code = c; return res; }, json(b) { res.body = b; }, send(b) { res.body = b; }, set() { return res; } };
  return res;
}
const gatewayFor = (map) => ({ calls: [], async getPayment(id) { this.calls.push(id); const v = map[id]; if (v instanceof Error) throw v; return v ?? null; }, async createPreference() { throw new Error("no"); } });
const signedPaymentReq = (id = "1001") => makeReq({ query: { "data.id": id, type: "payment" }, body: { type: "payment", data: { id } },
  headers: { "x-signature": sign(id, "req-1"), "x-request-id": "req-1" } });

test.beforeEach(() => { db.docs.clear(); seedMpOrder(db); });

test("firma inválida → 401 y no consulta a Mercado Pago", async () => {
  const gw = gatewayFor({ 1001: payment() });
  const res = makeRes();
  await handleMercadoPagoWebhook(makeReq({ query: { "data.id": "1001", type: "payment" }, headers: { "x-signature": "ts=1,v1=00", "x-request-id": "r" } }), res, { gateway: gw, webhookSecret: SECRET });
  assert.equal(res.code, 401);
  assert.deepEqual(gw.calls, []);
  assert.equal(db.read("pedidos", "order1").estado, "pendiente");
});

test("firma válida + pago aprobado → 200 y la orden queda confirmada", async () => {
  const gw = gatewayFor({ 1001: payment() });
  const res = makeRes();
  await handleMercadoPagoWebhook(signedPaymentReq(), res, { gateway: gw, webhookSecret: SECRET });
  assert.equal(res.code, 200);
  assert.deepEqual(res.body, { status: "applied" });
  assert.deepEqual(gw.calls, ["1001"]);
  assert.equal(db.read("pedidos", "order1").estado, "pagado");
});

test("el body NO es la fuente de verdad: se usa el estado devuelto por la API", async () => {
  const gw = gatewayFor({ 1001: payment({ status: "rejected" }) });
  const req = signedPaymentReq();
  req.body = { type: "payment", data: { id: "1001" }, status: "approved", action: "payment.approved" };
  const res = makeRes();
  await handleMercadoPagoWebhook(req, res, { gateway: gw, webhookSecret: SECRET });
  assert.equal(db.read("pedidos", "order1").estado, "pendiente");
  assert.equal(db.read("pedidos", "order1").pago.estado, "rejected");
});

test("notificación duplicada → 200 'duplicate' sin efectos extra", async () => {
  const gw = gatewayFor({ 1001: payment() });
  await handleMercadoPagoWebhook(signedPaymentReq(), makeRes(), { gateway: gw, webhookSecret: SECRET });
  const after = db.snapshot();
  const res = makeRes();
  await handleMercadoPagoWebhook(signedPaymentReq(), res, { gateway: gw, webhookSecret: SECRET });
  assert.equal(res.code, 200);
  assert.deepEqual(res.body, { status: "duplicate" });
  assert.equal(db.snapshot(), after);
});

test("tipos que no son 'payment' y pagos inexistentes se confirman con 200 (sin reintentos)", async () => {
  const gw = gatewayFor({});
  let res = makeRes();
  await handleMercadoPagoWebhook(makeReq({ query: { "data.id": "9", type: "merchant_order" }, headers: { "x-signature": sign("9", "r"), "x-request-id": "r" } }), res, { gateway: gw, webhookSecret: SECRET });
  assert.equal(res.code, 200); assert.equal(res.body.status, "ignored");
  res = makeRes();
  await handleMercadoPagoWebhook(signedPaymentReq("123456"), res, { gateway: gw, webhookSecret: SECRET });
  assert.equal(res.code, 200); assert.equal(res.body.reason, "pago_inexistente");
});

test("error transitorio al consultar Mercado Pago → 500 (para que reintente)", async () => {
  const gw = gatewayFor({ 1001: new Error("timeout") });
  const res = makeRes();
  await handleMercadoPagoWebhook(signedPaymentReq(), res, { gateway: gw, webhookSecret: SECRET });
  assert.equal(res.code, 500);
  assert.equal(db.read("pedidos", "order1").estado, "pendiente");
});

test("solo acepta POST", async () => {
  const res = makeRes();
  await handleMercadoPagoWebhook(makeReq({ method: "GET" }), res, { gateway: gatewayFor({}), webhookSecret: SECRET });
  assert.equal(res.code, 405);
});

test("sin WEBHOOK_SECRET no valida firma, pero igual consulta el estado real a la API", async () => {
  const gw = gatewayFor({ 1001: payment() });
  const res = makeRes();
  await handleMercadoPagoWebhook(makeReq({ query: { "data.id": "1001", type: "payment" } }), res, { gateway: gw, webhookSecret: "" });
  assert.equal(res.code, 200);
  assert.equal(db.read("pedidos", "order1").estado, "pagado");
});

test("deep link de retorno: valida parámetros y evita inyección", () => {
  assert.equal(buildReturnDeepLink("donjose://checkout/result", "success", "abc-123"), "donjose://checkout/result?result=success&orderId=abc-123");
  assert.equal(buildReturnDeepLink("https://x.app/r?a=1", "failure", "o1"), "https://x.app/r?a=1&result=failure&orderId=o1");
  assert.equal(buildReturnDeepLink("donjose://c", "hack", "o1"), null);
  assert.equal(buildReturnDeepLink("donjose://c", "success", "o1\"><script>"), null);
  assert.equal(buildReturnDeepLink("donjose://c", "success", undefined), null);
  const html = renderReturnPage("donjose://c?result=success&orderId=o1");
  assert.ok(html.includes("http-equiv=\"refresh\""));
  assert.ok(html.includes("&amp;orderId=o1"));
});
