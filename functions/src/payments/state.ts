/** Estado del pago de una orden (sub-objeto `pago.estado`). */
export type PagoEstado = "pending" | "approved" | "rejected" | "cancelled" | "refunded";

/**
 * Máquina de estados del pago. Un intento rechazado o cancelado puede
 * reintentarse (Checkout Pro permite reintentar con otro medio de pago), por eso
 * `rejected`/`cancelled` pueden volver a `pending` o pasar a `approved`.
 * `refunded` es terminal.
 */
export const allowedPagoTransitions: Record<PagoEstado, readonly PagoEstado[]> = {
  pending: ["approved", "rejected", "cancelled"],
  rejected: ["pending", "approved", "cancelled"],
  cancelled: ["pending", "approved"],
  approved: ["refunded"],
  refunded: [],
};

export function isPagoEstado(value: unknown): value is PagoEstado {
  return typeof value === "string" && Object.hasOwn(allowedPagoTransitions, value);
}

export function canTransitionPago(from: PagoEstado | null, to: PagoEstado): boolean {
  if (from === null) return true;
  return allowedPagoTransitions[from].includes(to);
}

/** Traduce el `status` de la API de Mercado Pago a nuestro estado. */
export function mapMercadoPagoStatus(status: string): PagoEstado | null {
  switch (status) {
    case "approved":
      return "approved";
    case "pending":
    case "in_process":
    case "in_mediation":
    case "authorized":
      return "pending";
    case "rejected":
      return "rejected";
    case "cancelled":
      return "cancelled";
    case "refunded":
    case "charged_back":
      return "refunded";
    default:
      return null;
  }
}
