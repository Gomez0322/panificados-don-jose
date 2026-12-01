import { PagoEstado } from "./state";

/** Pago tal como lo devuelve la API de Mercado Pago (campos que usamos). */
export interface GatewayPayment {
  id: string;
  status: string;
  statusDetail?: string;
  externalReference?: string;
  transactionAmount: number;
  currencyId: string;
}

export interface PreferenceItem {
  id: string;
  title: string;
  quantity: number;
  unitPrice: number;
  currencyId: string;
}

export interface PreferenceRequest {
  items: PreferenceItem[];
  externalReference: string;
  payerEmail?: string;
  backUrls: { success: string; failure: string; pending: string };
  notificationUrl: string;
  /** ISO-8601; vence la preferencia junto con la reserva de stock. */
  expirationDateTo: string;
  idempotencyKey: string;
}

export interface PreferenceResult {
  id: string;
  initPoint: string;
  sandboxInitPoint: string;
}

/** Datos del pago que guardamos en `pedidos/{id}.pago`. */
export interface PagoOrden {
  metodo: "mercadopago" | "efectivo";
  estado: PagoEstado;
  monto: number;
  preferenceId?: string;
  initPoint?: string;
  sandboxInitPoint?: string;
  mpPaymentId?: string;
  mpStatus?: string;
  mpStatusDetail?: string;
  requiereRevision?: boolean;
  motivoRevision?: string;
  actualizadoEn: FirebaseFirestore.Timestamp;
}

export interface PaymentGateway {
  createPreference(request: PreferenceRequest): Promise<PreferenceResult>;
  /** Devuelve `null` si el pago no existe (404). */
  getPayment(paymentId: string): Promise<GatewayPayment | null>;
}
