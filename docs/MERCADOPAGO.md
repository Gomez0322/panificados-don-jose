# Mercado Pago Checkout Pro – arquitectura y operación

## Flujo

1. `createOrder` (callable): valida stock, **calcula precios desde Firestore**, reserva stock 30 min y crea `pedidos/{id}` (estado `pendiente`, `pago: null`).
2. `createPaymentPreference` (callable): recalcula/valida el total contra los detalles guardados, crea la preferencia (REST) con `external_reference = orderId`, `back_urls`, `auto_return: approved`, `notification_url` y vencimiento igual al de la reserva. Guarda `pago {metodo: mercadopago, estado: pending, preferenceId…}`. Es idempotente (reutiliza la preferencia).
3. La app abre `init_point` con `url_launcher` y queda escuchando `pedidos/{id}` (`snapshots()`).
4. `mercadoPagoWebhook` (HTTPS): valida `x-signature`, **consulta el pago real a la API** y lo aplica en una transacción idempotente (`pagos_mercadopago/{paymentId}` + máquina de estados). Si `approved`: orden `confirmado`, factura `pagada`, entrega creada y carrito vaciado en la misma transacción.
5. `checkoutReturn` (HTTPS) recibe las `back_urls` (Mercado Pago solo admite http/https) y redirige a `donjose://checkout/result?result=…&orderId=…`. La app **no** confía en `result`: sólo espera el estado real en Firestore.
6. `expirePendingOrderReservations` (cada 5 min) cancela las órdenes de Mercado Pago sin pago aprobado cuando vence la reserva y libera el stock.

## Estados

- Orden: `pendiente → confirmado → preparado → enviado → entregado` (y `cancelado`).
- Pago (`pedidos.pago.estado`): `pending ⇄ rejected/cancelled → approved → refunded` (`refunded` es terminal). Un rechazo no cancela la orden: el usuario puede reintentar hasta que venza la reserva.
- Casos marcados con `pago.requiereRevision = true` (revisión/reembolso manual): pago aprobado en una orden ya cancelada/vencida, monto o moneda inconsistentes, segundo pago aprobado, reembolso posterior a la entrega, orden cobrada cancelada por un admin.

## Configuración

```bash
cd functions
cp .env.example .env            # editar FUNCTIONS_BASE_URL / APP_DEEP_LINK / MP_USE_SANDBOX
firebase functions:secrets:set MERCADOPAGO_ACCESS_TOKEN   # Access Token (Credenciales de prueba o producción)
firebase functions:secrets:set WEBHOOK_SECRET             # "Clave secreta" de Webhooks en el panel de Mercado Pago
```

En el panel de Mercado Pago (tu aplicación → Webhooks) configurá la URL
`https://<region>-<proyecto>.cloudfunctions.net/mercadoPagoWebhook` y el evento **Pagos**.
Si `WEBHOOK_SECRET` está vacío no se valida la firma (se registra una advertencia), pero igual se consulta el estado real a la API.

## Prueba en Sandbox

1. En Mercado Pago Developers creá una aplicación y **dos cuentas de prueba** (vendedor y comprador). Usá el Access Token de prueba del **vendedor** como `MERCADOPAGO_ACCESS_TOKEN`.
2. Ejecutá el flujo en un proyecto de Firebase de staging, con `MP_USE_SANDBOX=true` y credenciales de prueba. No despliegues funciones ni reglas de prueba sobre producción.
3. Corré la app, iniciá sesión, armá un carrito y elegí **Mercado Pago**.
4. En el checkout, ingresá con el usuario comprador de prueba y pagá con una tarjeta de prueba (https://www.mercadopago.com.ar/developers/es/docs/checkout-pro/additional-content/your-integrations/test/cards). El nombre del titular define el resultado: `APRO` (aprobado), `OTHE` (rechazado), `CONT` (pendiente).
5. Volvé con el botón "Volver al sitio": se abre la app por deep link y la pantalla cambia sola cuando el webhook actualiza Firestore.
6. Verificá en Firestore: `pedidos/{id}.pago.estado`, `facturas/factura-{id}`, `pagos_mercadopago/{paymentId}` y que `carritos/{uid}` desapareció.
7. Para probar idempotencia, reenviá la notificación desde el panel (Webhooks → Simular/Reenviar): el log debe mostrar `duplicate` y nada cambia.

> Nota: los pagos de prueba se acreditan con credenciales de prueba aunque el link sea `init_point`; `MP_USE_SANDBOX=true` solo es necesario si tu cuenta devuelve un `sandbox_init_point` distinto.

El emulador local de Functions sirve para probar callables desde la app, pero Mercado Pago no puede enviar callbacks ni webhooks a `127.0.0.1`. Para completar el flujo externo usá Functions de staging con una URL pública. `USE_LOCAL_FUNCTIONS` deja Auth y Firestore de la app conectados al proyecto cloud; el sandbox del proveedor no aísla los documentos de órdenes. Para datos totalmente aislados, usá el modo `USE_EMULATORS` de la app y probá la integración externa en staging.
