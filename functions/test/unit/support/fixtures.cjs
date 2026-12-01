"use strict";
const { Timestamp } = require("./fakeFirestore.cjs");

const MIN = 60 * 1000;
/** Orden de Mercado Pago pendiente de pago, con 2 líneas ($100 en total) y stock reservado. */
function seedMpOrder(db, overrides = {}) {
  const now = Date.now();
  db.seed("pedidos", "order1", {
    clienteId: "client1", authUid: "uid1", fecha: Timestamp.fromMillis(now), estado: "pendiente",
    total: 100, direccionId: "addr1", direccionSnapshot: { calle: "Mitre", ciudad: "Tunuyán" },
    metodoPagoId: "mercadopago", stockReservationActive: true,
    expiresAt: Timestamp.fromMillis(now + 20 * MIN),
    pago: { metodo: "mercadopago", estado: "pending", monto: 100, preferenceId: "pref1",
            initPoint: "https://mp/init", actualizadoEn: Timestamp.fromMillis(now) },
    ...overrides,
  });
  db.seed("detalles_pedido", "order1-detalle-0", { pedidoId: "order1", clienteId: "client1", productoId: "pan", cantidad: 2, precioUnitario: 30, total: 60 });
  db.seed("detalles_pedido", "order1-detalle-1", { pedidoId: "order1", clienteId: "client1", productoId: "torta", cantidad: 1, precioUnitario: 40, total: 40 });
  db.seed("stock", "stock-pan", { productoId: "pan", cantidadDisponible: 10, cantidadReservada: 2 });
  db.seed("stock", "stock-torta", { productoId: "torta", cantidadDisponible: 4, cantidadReservada: 1 });
  db.seed("productos", "pan", { nombre: "Pan de masa madre", precio: 30, activo: true });
  db.seed("productos", "torta", { nombre: "Torta de chocolate", precio: 40, activo: true });
  db.seed("user_access", "uid1", { userId: "user1", clientId: "client1" });
  db.seed("carritos", "uid1", { items: [{ productId: "pan", quantity: 2 }, { productId: "torta", quantity: 1 }] });
  return db;
}

function payment(overrides = {}) {
  return { id: "1001", status: "approved", statusDetail: "accredited", externalReference: "order1",
           transactionAmount: 100, currencyId: "ARS", ...overrides };
}

module.exports = { seedMpOrder, payment, MIN };
