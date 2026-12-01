import { GatewayPayment, PaymentGateway, PreferenceRequest, PreferenceResult } from "./types";

const API_BASE = "https://api.mercadopago.com";
const TIMEOUT_MS = 10_000;

export class PaymentGatewayError extends Error {
  constructor(
    message: string,
    readonly status: number | null,
  ) {
    super(message);
    this.name = "PaymentGatewayError";
  }
}

type FetchLike = typeof fetch;

/** Cliente de la API REST de Mercado Pago (Checkout Pro) sin dependencias. */
export class MercadoPagoRestGateway implements PaymentGateway {
  constructor(
    private readonly accessToken: string,
    private readonly fetchImpl: FetchLike = fetch,
  ) {
    if (!accessToken) throw new PaymentGatewayError("Falta MERCADOPAGO_ACCESS_TOKEN.", null);
  }

  async createPreference(request: PreferenceRequest): Promise<PreferenceResult> {
    const body = {
      items: request.items.map((item) => ({
        id: item.id,
        title: item.title,
        quantity: item.quantity,
        unit_price: item.unitPrice,
        currency_id: item.currencyId,
      })),
      external_reference: request.externalReference,
      ...(request.payerEmail ? { payer: { email: request.payerEmail } } : {}),
      back_urls: request.backUrls,
      auto_return: "approved",
      notification_url: request.notificationUrl,
      expires: true,
      expiration_date_to: request.expirationDateTo,
      binary_mode: false,
    };
    const json = await this.request("POST", "/checkout/preferences", body, request.idempotencyKey);
    const id = typeof json.id === "string" ? json.id : undefined;
    const initPoint = typeof json.init_point === "string" ? json.init_point : undefined;
    const sandbox = typeof json.sandbox_init_point === "string" ? json.sandbox_init_point : "";
    if (!id || !initPoint) {
      throw new PaymentGatewayError("Respuesta de preferencia inválida.", null);
    }
    return { id, initPoint, sandboxInitPoint: sandbox };
  }

  async getPayment(paymentId: string): Promise<GatewayPayment | null> {
    if (!/^\d+$/.test(paymentId)) return null;
    let json: Record<string, unknown>;
    try {
      json = await this.request("GET", `/v1/payments/${paymentId}`);
    } catch (error) {
      if (error instanceof PaymentGatewayError && error.status === 404) return null;
      throw error;
    }
    const status = typeof json.status === "string" ? json.status : "";
    const amount = typeof json.transaction_amount === "number" ? json.transaction_amount : NaN;
    if (!status || !Number.isFinite(amount)) {
      throw new PaymentGatewayError("Respuesta de pago inválida.", null);
    }
    return {
      id: String(json.id ?? paymentId),
      status,
      statusDetail: typeof json.status_detail === "string" ? json.status_detail : undefined,
      externalReference:
        typeof json.external_reference === "string" ? json.external_reference : undefined,
      transactionAmount: amount,
      currencyId: typeof json.currency_id === "string" ? json.currency_id : "",
    };
  }

  private async request(
    method: "GET" | "POST",
    path: string,
    body?: unknown,
    idempotencyKey?: string,
  ): Promise<Record<string, unknown>> {
    let response: Response;
    try {
      response = await this.fetchImpl(`${API_BASE}${path}`, {
        method,
        headers: {
          Authorization: `Bearer ${this.accessToken}`,
          "Content-Type": "application/json",
          ...(idempotencyKey ? { "X-Idempotency-Key": idempotencyKey } : {}),
        },
        body: body === undefined ? undefined : JSON.stringify(body),
        signal: AbortSignal.timeout(TIMEOUT_MS),
      });
    } catch {
      throw new PaymentGatewayError("No se pudo contactar a Mercado Pago.", null);
    }
    if (!response.ok) {
      throw new PaymentGatewayError(`Mercado Pago respondió ${response.status}.`, response.status);
    }
    const json: unknown = await response.json();
    if (json === null || typeof json !== "object") {
      throw new PaymentGatewayError("Respuesta inválida de Mercado Pago.", null);
    }
    return json as Record<string, unknown>;
  }
}
