import { createHmac, timingSafeEqual } from "node:crypto";

export interface SignatureInput {
  secret: string;
  signatureHeader: string | undefined;
  requestId: string | undefined;
  dataId: string | undefined;
}

/**
 * Valida el header `x-signature` de Mercado Pago:
 *   manifest = "id:{data.id};request-id:{x-request-id};ts:{ts};"
 *   v1 = HMAC-SHA256(manifest, secret) en hexadecimal.
 * Los componentes ausentes se omiten del manifest, según la documentación.
 */
export function verifyMercadoPagoSignature(input: SignatureInput): boolean {
  const { secret, signatureHeader, requestId, dataId } = input;
  if (!secret || !signatureHeader) return false;

  let ts: string | undefined;
  let v1: string | undefined;
  for (const part of signatureHeader.split(",")) {
    const [key, ...rest] = part.split("=");
    const value = rest.join("=").trim();
    if (key.trim() === "ts") ts = value;
    if (key.trim() === "v1") v1 = value;
  }
  if (!ts || !v1) return false;

  // Los ids alfanuméricos deben ir en minúsculas.
  const id = dataId && /^[A-Za-z0-9]+$/.test(dataId) ? dataId.toLowerCase() : dataId;
  let manifest = "";
  if (id) manifest += `id:${id};`;
  if (requestId) manifest += `request-id:${requestId};`;
  manifest += `ts:${ts};`;

  const expected = createHmac("sha256", secret).update(manifest).digest();
  let received: Buffer;
  try {
    received = Buffer.from(v1, "hex");
  } catch {
    return false;
  }
  return received.length === expected.length && timingSafeEqual(received, expected);
}
