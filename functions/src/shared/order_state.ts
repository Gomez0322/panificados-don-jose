export type OrderState =
  | "pendiente_pago"
  | "pagado"
  | "en_preparacion"
  | "listo"
  | "entregado"
  | "cancelado";

const legacyOrderStates: Record<string, OrderState> = {
  pendiente: "pendiente_pago",
  confirmado: "pagado",
  preparado: "en_preparacion",
  enviado: "listo",
};

export const allowedOrderTransitions: Record<OrderState, readonly OrderState[]> = {
  pendiente_pago: ["pagado", "cancelado"],
  pagado: ["en_preparacion", "cancelado"],
  en_preparacion: ["listo", "cancelado"],
  listo: ["entregado", "cancelado"],
  entregado: [],
  cancelado: [],
};

export function normalizeOrderState(value: unknown): OrderState | null {
  if (typeof value !== "string") return null;
  if (Object.hasOwn(allowedOrderTransitions, value)) return value as OrderState;
  return legacyOrderStates[value] ?? null;
}

export function isOrderStatus(value: unknown): value is string {
  return normalizeOrderState(value) !== null;
}

export function canTransitionOrder(from: unknown, to: unknown): boolean {
  const current = normalizeOrderState(from);
  const next = normalizeOrderState(to);
  return current !== null && next !== null &&
    allowedOrderTransitions[current].includes(next);
}
