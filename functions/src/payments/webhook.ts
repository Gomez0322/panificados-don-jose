import { logger } from "firebase-functions/v2";
import { onRequest, Request } from "firebase-functions/v2/https";
import { APP_DEEP_LINK, MERCADOPAGO_ACCESS_TOKEN, WEBHOOK_SECRET } from "./config";
import { MercadoPagoRestGateway } from "./gateway";
import { applyMercadoPagoPayment } from "./processPayment";
import { verifyMercadoPagoSignature } from "./signature";
import { PaymentGateway } from "./types";

/** Subconjunto de Response que usamos (facilita las pruebas). */
export interface ResponseLike {
  status(code: number): ResponseLike;
  json(body: unknown): void;
  send(body: string): void;
  set(name: string, value: string): unknown;
}

export interface WebhookDeps {
  gateway: PaymentGateway;
  /** Vacío ⇒ no se valida la firma (se avisa en logs). */
  webhookSecret: string;
}

function firstString(value: unknown): string | undefined {
  if (Array.isArray(value)) return firstString(value[0]);
  return typeof value === "string" || typeof value === "number" ? String(value) : undefined;
}

/**
 * Procesa una notificación de Mercado Pago:
 *  1. valida la firma `x-signature` (si hay secreto configurado),
 *  2. consulta el estado REAL del pago a la API (el body no se toma como verdad),
 *  3. lo aplica de forma idempotente a la orden.
 * 2xx = no reintentar; 5xx = Mercado Pago reintenta.
 */
export async function handleMercadoPagoWebhook(req: Request, res: ResponseLike, deps: WebhookDeps): Promise<void> {
  if (req.method !== "POST") {
    res.status(405).json({ error: "method_not_allowed" });
    return;
  }
  const body = (req.body ?? {}) as Record<string, unknown>;
  const bodyData = (body.data ?? {}) as Record<string, unknown>;
  const dataId = firstString(req.query["data.id"]) ?? firstString(bodyData.id) ?? firstString(req.query.id);
  const type = firstString(req.query.type) ?? firstString(req.query.topic) ?? firstString(body.type) ?? firstString(body.topic);

  if (deps.webhookSecret) {
    const valid = verifyMercadoPagoSignature({
      secret: deps.webhookSecret,
      signatureHeader: req.header("x-signature"),
      requestId: req.header("x-request-id"),
      dataId: firstString(req.query["data.id"]) ?? dataId,
    });
    if (!valid) {
      logger.warn("Webhook de Mercado Pago con firma inválida.");
      res.status(401).json({ error: "invalid_signature" });
      return;
    }
  } else {
    logger.warn("WEBHOOK_SECRET vacío: no se valida la firma del webhook.");
  }

  if (type !== "payment" || !dataId) {
    res.status(200).json({ status: "ignored", reason: "tipo_no_soportado" });
    return;
  }

  try {
    const payment = await deps.gateway.getPayment(dataId);
    if (!payment) {
      res.status(200).json({ status: "ignored", reason: "pago_inexistente" });
      return;
    }
    const result = await applyMercadoPagoPayment(payment);
    if (result.outcome === "flagged") {
      logger.error("Pago de Mercado Pago requiere revisión manual", result);
    }
    res.status(200).json({ status: result.outcome });
  } catch (error) {
    logger.error("Fallo procesando el webhook de Mercado Pago", error);
    res.status(500).json({ error: "processing_failed" });
  }
}

export const mercadoPagoWebhook = onRequest(
  { secrets: [MERCADOPAGO_ACCESS_TOKEN, WEBHOOK_SECRET] },
  (req, res) =>
    handleMercadoPagoWebhook(req, res as unknown as ResponseLike, {
      gateway: new MercadoPagoRestGateway(MERCADOPAGO_ACCESS_TOKEN.value()),
      webhookSecret: WEBHOOK_SECRET.value(),
    }),
);

const RESULTS = ["success", "failure", "pending"] as const;
type CheckoutResult = (typeof RESULTS)[number];

/** Construye el deep link de retorno; devuelve `null` si los parámetros no son válidos. */
export function buildReturnDeepLink(base: string, result: unknown, orderId: unknown): string | null {
  const status = RESULTS.find((value) => value === result) as CheckoutResult | undefined;
  if (!status || typeof orderId !== "string" || !/^[A-Za-z0-9_-]{1,64}$/.test(orderId)) return null;
  const separator = base.includes("?") ? "&" : "?";
  return `${base}${separator}result=${status}&orderId=${encodeURIComponent(orderId)}`;
}

/**
 * Mercado Pago solo admite URLs http(s) en `back_urls`; esta página intermedia
 * redirige al deep link de la app. La app NO confía en `result`: solo lo usa
 * para mostrar la pantalla y espera la confirmación real (webhook → Firestore).
 */
export function renderReturnPage(deepLink: string): string {
  const escaped = deepLink.replace(/&/g, "&amp;").replace(/"/g, "&quot;").replace(/</g, "&lt;");
  return `<!doctype html><html lang="es"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<meta http-equiv="refresh" content="0;url=${escaped}">
<title>Volviendo a Panificados Don José</title>
<style>body{font-family:sans-serif;text-align:center;padding:48px 24px;color:#30251F;background:#F9F5EF}
a{display:inline-block;margin-top:24px;padding:14px 22px;border-radius:12px;background:#B9573F;color:#fff;text-decoration:none}</style>
</head><body><h1>Volviendo a la app…</h1>
<p>Si no se abre automáticamente, tocá el botón.</p>
<a href="${escaped}">Abrir Panificados Don José</a>
<script>window.location.replace(${JSON.stringify(deepLink).replace(/</g, "\\u003c")});</script>
</body></html>`;
}

export const checkoutReturn = onRequest((req, res) => {
  const link = buildReturnDeepLink(APP_DEEP_LINK.value(), req.query.result, req.query.orderId);
  if (!link) {
    res.status(400).send("Solicitud inválida.");
    return;
  }
  res.set("Cache-Control", "no-store");
  res.set("X-Content-Type-Options", "nosniff");
  res.status(200).send(renderReturnPage(link));
});
