"use strict";
const test = require("node:test");
const assert = require("node:assert/strict");
const { MercadoPagoRestGateway, PaymentGatewayError } = require("../../lib/payments/gateway.js");

const ok = (json, status = 200) => ({ ok: status < 400, status, json: async () => json });
const pref = { items: [{ id: "pan", title: "Pan", quantity: 2, unitPrice: 30, currencyId: "ARS" }], externalReference: "order1",
  payerEmail: "a@gmail.com", backUrls: { success: "https://s", failure: "https://f", pending: "https://p" },
  notificationUrl: "https://n", expirationDateTo: "2026-11-29T20:00:00.000Z", idempotencyKey: "pref-order1" };

test("createPreference envía el payload de Checkout Pro y autentica con Bearer", async () => {
  let call;
  const gw = new MercadoPagoRestGateway("TOKEN", async (url, init) => { call = { url, init }; return ok({ id: "p1", init_point: "https://i", sandbox_init_point: "https://s" }); });
  const result = await gw.createPreference(pref);
  assert.deepEqual(result, { id: "p1", initPoint: "https://i", sandboxInitPoint: "https://s" });
  assert.equal(call.url, "https://api.mercadopago.com/checkout/preferences");
  assert.equal(call.init.method, "POST");
  assert.equal(call.init.headers.Authorization, "Bearer TOKEN");
  assert.equal(call.init.headers["X-Idempotency-Key"], "pref-order1");
  const body = JSON.parse(call.init.body);
  assert.equal(body.auto_return, "approved");
  assert.equal(body.external_reference, "order1");
  assert.equal(body.notification_url, "https://n");
  assert.deepEqual(body.back_urls, pref.backUrls);
  assert.deepEqual(body.items[0], { id: "pan", title: "Pan", quantity: 2, unit_price: 30, currency_id: "ARS" });
  assert.equal(body.expires, true);
  assert.equal(body.payer.email, "a@gmail.com");
});

test("getPayment normaliza la respuesta; 404 → null; 5xx → error; id no numérico → null sin red", async () => {
  const gw = new MercadoPagoRestGateway("T", async (url) => {
    if (url.endsWith("/404")) return ok({}, 404);
    if (url.endsWith("/500")) return ok({}, 500);
    return ok({ id: 1001, status: "approved", status_detail: "accredited", external_reference: "order1", transaction_amount: 100.5, currency_id: "ARS" });
  });
  assert.deepEqual(await gw.getPayment("1001"), { id: "1001", status: "approved", statusDetail: "accredited", externalReference: "order1", transactionAmount: 100.5, currencyId: "ARS" });
  assert.equal(await gw.getPayment("404"), null);
  await assert.rejects(gw.getPayment("500"), (e) => e instanceof PaymentGatewayError && e.status === 500);
  assert.equal(await gw.getPayment("../../x"), null);
});

test("errores de red y falta de token", async () => {
  const gw = new MercadoPagoRestGateway("T", async () => { throw new Error("ECONNRESET"); });
  await assert.rejects(gw.getPayment("1"), (e) => e instanceof PaymentGatewayError && e.status === null);
  assert.throws(() => new MercadoPagoRestGateway(""), PaymentGatewayError);
  const bad = new MercadoPagoRestGateway("T", async () => ok({ id: "x" }));
  await assert.rejects(bad.createPreference(pref), PaymentGatewayError);
});
