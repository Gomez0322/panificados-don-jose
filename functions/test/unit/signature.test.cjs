"use strict";
const test = require("node:test");
const assert = require("node:assert/strict");
const { createHmac } = require("node:crypto");
const { verifyMercadoPagoSignature } = require("../../lib/payments/signature.js");

const secret = "s3cret";
const sign = (manifest, key = secret) => createHmac("sha256", key).update(manifest).digest("hex");

test("firma válida con data.id, request-id y ts", () => {
  const header = `ts=1700000000000,v1=${sign("id:123456;request-id:req-1;ts:1700000000000;")}`;
  assert.equal(verifyMercadoPagoSignature({ secret, signatureHeader: header, requestId: "req-1", dataId: "123456" }), true);
});

test("data.id alfanumérico se normaliza a minúsculas", () => {
  const header = `ts=1,v1=${sign("id:abc123;request-id:r;ts:1;")}`;
  assert.equal(verifyMercadoPagoSignature({ secret, signatureHeader: header, requestId: "r", dataId: "ABC123" }), true);
});

test("omite del manifest los componentes ausentes", () => {
  const header = `ts=5,v1=${sign("ts:5;")}`;
  assert.equal(verifyMercadoPagoSignature({ secret, signatureHeader: header, requestId: undefined, dataId: undefined }), true);
});

test("rechaza secreto incorrecto, id alterado, header ausente o malformado", () => {
  const good = `ts=1,v1=${sign("id:1;request-id:r;ts:1;")}`;
  assert.equal(verifyMercadoPagoSignature({ secret: "otro", signatureHeader: good, requestId: "r", dataId: "1" }), false);
  assert.equal(verifyMercadoPagoSignature({ secret, signatureHeader: good, requestId: "r", dataId: "2" }), false);
  assert.equal(verifyMercadoPagoSignature({ secret, signatureHeader: undefined, requestId: "r", dataId: "1" }), false);
  assert.equal(verifyMercadoPagoSignature({ secret, signatureHeader: "basura", requestId: "r", dataId: "1" }), false);
  assert.equal(verifyMercadoPagoSignature({ secret, signatureHeader: "ts=1,v1=zz", requestId: "r", dataId: "1" }), false);
  assert.equal(verifyMercadoPagoSignature({ secret: "", signatureHeader: good, requestId: "r", dataId: "1" }), false);
});
