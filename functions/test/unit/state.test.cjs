"use strict";
const test = require("node:test");
const assert = require("node:assert/strict");
const { allowedPagoTransitions, canTransitionPago, mapMercadoPagoStatus, isPagoEstado } = require("../../lib/payments/state.js");

test("mapea estados de Mercado Pago", () => {
  const cases = { approved: "approved", pending: "pending", in_process: "pending", in_mediation: "pending",
    authorized: "pending", rejected: "rejected", cancelled: "cancelled", refunded: "refunded", charged_back: "refunded" };
  for (const [mp, ours] of Object.entries(cases)) assert.equal(mapMercadoPagoStatus(mp), ours, mp);
  assert.equal(mapMercadoPagoStatus("algo_nuevo"), null);
});

test("transiciones estrictas del pago", () => {
  assert.equal(canTransitionPago(null, "pending"), true);
  assert.equal(canTransitionPago("pending", "approved"), true);
  assert.equal(canTransitionPago("rejected", "approved"), true, "reintento tras rechazo");
  assert.equal(canTransitionPago("approved", "refunded"), true);
  assert.equal(canTransitionPago("approved", "pending"), false);
  assert.equal(canTransitionPago("approved", "rejected"), false);
  assert.equal(canTransitionPago("refunded", "approved"), false);
  assert.deepEqual(allowedPagoTransitions.refunded, []);
  assert.equal(isPagoEstado("approved"), true);
  assert.equal(isPagoEstado("toString"), false);
});
