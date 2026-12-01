"use strict";
const test = require("node:test");
const assert = require("node:assert/strict");
const { installFakeDb, Timestamp } = require("./support/fakeFirestore.cjs");
const { seedMpOrder, MIN } = require("./support/fixtures.cjs");

const db = installFakeDb();
const orders = require("../../lib/orders.js");

const user = { auth: { uid: "uid1", token: { email_verified: true, email: "ana@gmail.com" } } };
const admin = { auth: { uid: "adm", token: { email_verified: true, admin: true } } };
const call = (fn, request) => fn.run({ rawRequest: {}, ...request });

function seedCatalog() {
  db.seed("user_access", "uid1", { userId: "user1", clientId: "client1" });
  db.seed("direcciones", "addr1", { clienteId: "client1", calle: "Mitre", ciudad: "Tunuyán" });
  db.seed("productos", "pan", { nombre: "Pan", precio: 30, activo: true });
  db.seed("productos", "torta", { nombre: "Torta", precio: 40, activo: true });
  db.seed("stock", "stock-pan", { productoId: "pan", cantidadDisponible: 10, cantidadReservada: 0 });
  db.seed("stock", "stock-torta", { productoId: "torta", cantidadDisponible: 4, cantidadReservada: 0 });
}

test.beforeEach(() => db.docs.clear());

test("createOrder: precio calculado en el servidor, reserva stock, guarda authUid y es idempotente", async () => {
  seedCatalog();
  const data = { addressId: "addr1", idempotencyKey: "key-1234567890abcdef",
    items: [{ productId: "pan", quantity: 2, price: 0.01 }, { productId: "torta", quantity: 1 }] };
  const first = await call(orders.createOrder, { ...user, data });
  assert.equal(first.total, 100, "ignora cualquier precio enviado por el cliente");
  const order = db.read("pedidos", first.id);
  assert.equal(order.authUid, "uid1");
  assert.equal(order.pago, null);
  assert.equal(order.estado, "pendiente_pago");
  assert.equal(order.stockReservationActive, true);
  assert.equal(order.stockStatus, "reservado");
  assert.equal(db.read("stock", "stock-pan").cantidadReservada, 2);
  assert.equal(
    [...db.docs.keys()].filter((path) => path.startsWith("auditoria/")).length,
    2,
  );

  const again = await call(orders.createOrder, { ...user, data });
  assert.equal(again.id, first.id);
  assert.equal(db.read("stock", "stock-pan").cantidadReservada, 2, "no reserva dos veces");
});

test("createOrder: rechaza stock insuficiente", async () => {
  seedCatalog();
  await assert.rejects(call(orders.createOrder, { ...user, data: { addressId: "addr1", idempotencyKey: "key-1234567890abcdef", items: [{ productId: "torta", quantity: 5 }] } }),
    { code: "failed-precondition" });
});

test("finalizeCheckout (efectivo): registra pago pending, crea factura/entrega y vacía el carrito atómicamente", async () => {
  seedMpOrder(db, { pago: null, metodoPagoId: null });
  db.seed("metodos_pago", "efectivo", { nombre: "Efectivo", tipo: "efectivo", activo: true });
  const r = await call(orders.finalizeCheckout, { ...user, data: { orderId: "order1", methodId: "efectivo" } });
  assert.deepEqual(r, { invoiceId: "factura-order1", paymentStatus: "pending" });
  const order = db.read("pedidos", "order1");
  assert.equal(order.metodoPagoId, "efectivo");
  assert.equal(order.pago.metodo, "efectivo");
  assert.equal(order.pago.estado, "pending");
  assert.equal(order.estado, "pendiente", "el efectivo lo confirma el administrador");
  assert.equal(db.read("facturas", "factura-order1").estado, "pendiente");
  assert.equal(db.read("carritos", "uid1"), undefined);

  const snap = db.snapshot();
  await call(orders.finalizeCheckout, { ...user, data: { orderId: "order1", methodId: "efectivo" } });
  assert.equal(db.snapshot(), snap, "reintento idempotente");
});

test("finalizeCheckout: ya no acepta transferencia manual ni métodos inactivos ni órdenes ajenas", async () => {
  seedMpOrder(db, { pago: null, metodoPagoId: null });
  db.seed("metodos_pago", "transferencia", { nombre: "Transferencia", tipo: "transferencia", activo: true });
  db.seed("metodos_pago", "efectivo", { nombre: "Efectivo", tipo: "efectivo", activo: false });
  await assert.rejects(call(orders.finalizeCheckout, { ...user, data: { orderId: "order1", methodId: "transferencia" } }), { code: "failed-precondition" });
  await assert.rejects(call(orders.finalizeCheckout, { ...user, data: { orderId: "order1", methodId: "efectivo" } }), { code: "failed-precondition" });
  db.seed("user_access", "uid9", { clientId: "otro" });
  await assert.rejects(call(orders.finalizeCheckout, { auth: { uid: "uid9", token: { email_verified: true } }, data: { orderId: "order1", methodId: "efectivo" } }), { code: "permission-denied" });
});

test("expireReservation: libera orden de Mercado Pago sin pagar y no toca las pagadas ni las de efectivo", async () => {
  seedMpOrder(db, { expiresAt: Timestamp.fromMillis(Date.now() - MIN) });
  const r = await orders.expireReservation("order1", Timestamp.now());
  assert.equal(r.expired, true);
  const order = db.read("pedidos", "order1");
  assert.equal(order.estado, "cancelado");
  assert.equal(order.motivoCancelacion, "reserva_expirada");
  assert.equal(order.pago.estado, "cancelled");
  assert.equal(db.read("stock", "stock-pan").cantidadReservada, 0);
  assert.equal((await orders.expireReservation("order1", Timestamp.now())).expired, false, "idempotente");
  assert.equal(db.read("stock", "stock-pan").cantidadReservada, 0);

  db.docs.clear(); seedMpOrder(db, { expiresAt: Timestamp.fromMillis(Date.now() - MIN), estado: "confirmado" });
  assert.equal((await orders.expireReservation("order1", Timestamp.now())).expired, false);

  db.docs.clear(); seedMpOrder(db, { expiresAt: Timestamp.fromMillis(Date.now() - MIN), metodoPagoId: "efectivo",
    pago: { metodo: "efectivo", estado: "pending", monto: 100, actualizadoEn: Timestamp.now() } });
  assert.equal((await orders.expireReservation("order1", Timestamp.now())).expired, false);
});

test("expireReservation: una orden MP aún vigente no expira", async () => {
  seedMpOrder(db);
  assert.equal((await orders.expireReservation("order1", Timestamp.now())).expired, false);
});

test("updateOrderStatus: el admin no puede confirmar una orden de Mercado Pago sin pago aprobado", async () => {
  seedMpOrder(db);
  await assert.rejects(call(orders.updateOrderStatus, { ...admin, data: { orderId: "order1", status: "confirmado" } }), { code: "failed-precondition" });
  assert.equal(db.read("pedidos", "order1").estado, "pendiente");
});

test("updateOrderStatus: las transiciones estrictas consumen stock al preparar y lo reintegran al cancelar", async () => {
  seedMpOrder(db, { estado: "enviado", pago: { metodo: "mercadopago", estado: "approved", monto: 100, actualizadoEn: Timestamp.now() } });
  await call(orders.updateOrderStatus, { ...admin, data: { orderId: "order1", status: "entregado" } });
  assert.equal(db.read("stock", "stock-pan").cantidadDisponible, 8);
  assert.equal(db.read("stock", "stock-pan").cantidadReservada, 0);
  assert.equal(db.read("pedidos", "order1").stockConsumed, true);
  await call(orders.updateOrderStatus, { ...admin, data: { orderId: "order1", status: "entregado" } });
  assert.equal(db.read("stock", "stock-pan").cantidadDisponible, 8, "no descuenta dos veces");

  db.docs.clear();
  seedMpOrder(db, { estado: "pagado", pago: { metodo: "mercadopago", estado: "approved", monto: 100, actualizadoEn: Timestamp.now() } });
  await call(orders.updateOrderStatus, { ...admin, data: { orderId: "order1", status: "en_preparacion" } });
  assert.equal(db.read("stock", "stock-pan").cantidadDisponible, 8);
  assert.equal(db.read("stock", "stock-pan").cantidadReservada, 0);
  assert.equal(db.read("pedidos", "order1").stockConsumed, true);
  await call(orders.updateOrderStatus, { ...admin, data: { orderId: "order1", status: "cancelado" } });
  const order = db.read("pedidos", "order1");
  assert.equal(order.estado, "cancelado");
  assert.equal(order.pago.requiereRevision, true);
  assert.equal(order.stockStatus, "reintegrado");
  assert.equal(db.read("stock", "stock-pan").cantidadDisponible, 10);
  assert.equal(db.read("stock", "stock-pan").cantidadReservada, 0);
});

test("updateOrderStatus: requiere admin y respeta transiciones", async () => {
  seedMpOrder(db, { estado: "pagado", pago: { metodo: "mercadopago", estado: "approved", monto: 100, actualizadoEn: Timestamp.now() } });
  await assert.rejects(call(orders.updateOrderStatus, { ...user, data: { orderId: "order1", status: "en_preparacion" } }), { code: "permission-denied" });
  await assert.rejects(call(orders.updateOrderStatus, { ...admin, data: { orderId: "order1", status: "entregado" } }), { code: "failed-precondition" });
});

test("la máquina de estados bloquea saltos y audita la transición aplicada", async () => {
  seedMpOrder(db, {
    estado: "pendiente_pago",
    metodoPagoId: "efectivo",
    pago: { metodo: "efectivo", estado: "pending", monto: 100, actualizadoEn: Timestamp.now() },
  });
  await assert.rejects(
    call(orders.updateOrderStatus, { ...admin, data: { orderId: "order1", status: "en_preparacion" } }),
    { code: "failed-precondition" },
  );
  await call(orders.updateOrderStatus, { ...admin, data: { orderId: "order1", status: "pagado" } });
  const savedOrder = db.read("pedidos", "order1");
  assert.equal(savedOrder.estado, "pagado");
  assert.equal(db.read("stock", "stock-pan").cantidadReservada, 2);
  const events = [...db.docs.entries()]
    .filter(([path]) => path.startsWith("auditoria/"))
    .map(([, event]) => event);
  assert.ok(events.some((event) =>
    event.accion === "pedido.estado_cambiado" &&
    event.detalle.estadoAnterior === "pendiente_pago" &&
    event.detalle.estadoNuevo === "pagado"));
});
