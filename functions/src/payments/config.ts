import { defineBoolean, defineSecret, defineString } from "firebase-functions/params";

/** Secretos: `firebase functions:secrets:set <NOMBRE>`. Solo viven en el backend. */
export const MERCADOPAGO_ACCESS_TOKEN = defineSecret("MERCADOPAGO_ACCESS_TOKEN");
export const WEBHOOK_SECRET = defineSecret("WEBHOOK_SECRET");

/** Parámetros no secretos: `functions/.env` (ver `.env.example`). */
export const FUNCTIONS_BASE_URL = defineString("FUNCTIONS_BASE_URL", {
  description: "URL base pública de las funciones, ej. https://us-central1-<proyecto>.cloudfunctions.net",
});
export const APP_DEEP_LINK = defineString("APP_DEEP_LINK", {
  default: "donjose://checkout/result",
  description: "Deep link de la app al que redirige checkoutReturn.",
});
export const MP_USE_SANDBOX = defineBoolean("MP_USE_SANDBOX", {
  default: false,
  description: "Si es true se devuelve sandbox_init_point en vez de init_point.",
});
