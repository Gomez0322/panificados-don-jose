const assert = require("node:assert/strict");
const { readFileSync } = require("node:fs");
const { join } = require("node:path");
const {
  after,
  before,
  beforeEach,
  test,
} = require("node:test");
const {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} = require("@firebase/rules-unit-testing");
const {
  collection,
  deleteDoc,
  doc,
  getDoc,
  getDocs,
  query,
  serverTimestamp,
  setDoc,
  updateDoc,
  where,
} = require("firebase/firestore");

const projectId = "demo-donjose";
let environment;

before(async () => {
  environment = await initializeTestEnvironment({
    projectId,
    firestore: {
      rules: readFileSync(join(__dirname, "..", "..", "firestore.rules"), "utf8"),
    },
  });
});

after(async () => {
  await environment.cleanup();
});

beforeEach(async () => {
  await environment.clearFirestore();
  await environment.withSecurityRulesDisabled(async (context) => {
    const firestore = context.firestore();
    await Promise.all([
      setDoc(doc(firestore, "user_access/uid-a"), {
        userId: "profile-a",
        clientId: "client-a",
      }),
      setDoc(doc(firestore, "user_access/uid-b"), {
        userId: "profile-b",
        clientId: "client-b",
      }),
      setDoc(doc(firestore, "usuarios/profile-a"), {
        authUid: "uid-a",
        nombre: "Cliente A",
        email: "a@example.test",
        rol: "vendedor",
      }),
      setDoc(doc(firestore, "clientes/client-a"), {
        authUid: "uid-a",
        nombre: "Cliente A",
        email: "a@example.test",
      }),
      setDoc(doc(firestore, "clientes/client-b"), {
        authUid: "uid-b",
        nombre: "Cliente B",
        email: "b@example.test",
      }),
      setDoc(doc(firestore, "pedidos/order-a"), {
        clienteId: "client-a",
        total: 25,
        estado: "pendiente",
      }),
      setDoc(doc(firestore, "pedidos/order-b"), {
        clienteId: "client-b",
        total: 40,
        estado: "pendiente",
      }),
      setDoc(doc(firestore, "detalles_pedido/detail-a"), {
        clienteId: "client-a",
        pedidoId: "order-a",
        cantidad: 1,
      }),
      setDoc(doc(firestore, "detalles_pedido/detail-b"), {
        clienteId: "client-b",
        pedidoId: "order-b",
        cantidad: 1,
      }),
      setDoc(doc(firestore, "detalles_pedido/detail-owner-mismatch"), {
        clienteId: "client-a",
        pedidoId: "order-b",
        cantidad: 1,
      }),
      setDoc(doc(firestore, "facturas/invoice-a"), {
        clienteId: "client-a",
        total: 25,
        estado: "pendiente",
      }),
      setDoc(doc(firestore, "facturas/invoice-b"), {
        clienteId: "client-b",
        total: 40,
        estado: "pendiente",
      }),
      setDoc(doc(firestore, "detalles_factura/invoice-detail-a"), {
        clienteId: "client-a",
        facturaId: "invoice-a",
      }),
      setDoc(doc(firestore, "detalles_factura/invoice-detail-b"), {
        clienteId: "client-b",
        facturaId: "invoice-b",
      }),
      setDoc(doc(firestore, "detalles_factura/invoice-owner-mismatch"), {
        clienteId: "client-a",
        facturaId: "invoice-b",
      }),
      setDoc(doc(firestore, "entregas/delivery-a"), {
        pedidoId: "order-a",
        estado: "pendiente",
      }),
      setDoc(doc(firestore, "auditoria/event-a"), {
        timestamp: new Date(),
        actorUid: "uid-a",
        accion: "pedido.estado_cambiado",
        entidadId: "order-a",
        detalle: { estadoNuevo: "pagado" },
      }),
      setDoc(doc(firestore, "productos/product-a"), {
        nombre: "Pan de prueba",
        precio: 10,
        activo: true,
      }),
      setDoc(doc(firestore, "stock/stock-a"), {
        productoId: "product-a",
        cantidadDisponible: 10,
        cantidadReservada: 0,
      }),
      setDoc(doc(firestore, "stock/stock-reserved"), {
        productoId: "product-a",
        cantidadDisponible: 5,
        cantidadReservada: 2,
      }),
      setDoc(doc(firestore, "stock/stock-legacy"), {
        productoId: "product-a",
        cantidadDisponible: 10,
      }),
      setDoc(doc(firestore, "categorias/categoria-a"), {
        nombre: "Panes",
        activa: true,
      }),
      setDoc(doc(firestore, "metodos_pago/efectivo"), {
        nombre: "Efectivo",
        tipo: "efectivo",
        activo: true,
      }),
      setDoc(doc(firestore, "metodos_pago/inactivo"), {
        nombre: "Inactivo",
        tipo: "otro",
        activo: false,
      }),
    ]);
  });
});

function customerDb(uid = "uid-a") {
  return environment
    .authenticatedContext(uid, { email_verified: true })
    .firestore();
}

test("un cliente consulta su propio pedido y no el de otra cuenta", async () => {
  const firestore = customerDb();
  await assertSucceeds(getDoc(doc(firestore, "pedidos/order-a")));
  await assertSucceeds(getDoc(doc(firestore, "detalles_pedido/detail-a")));
  await assertSucceeds(getDoc(doc(firestore, "facturas/invoice-a")));
  await assertSucceeds(
    getDoc(doc(firestore, "detalles_factura/invoice-detail-a")),
  );
  await assertSucceeds(getDoc(doc(firestore, "entregas/delivery-a")));
  await assertFails(getDoc(doc(firestore, "pedidos/order-b")));
  await assertFails(getDoc(doc(firestore, "detalles_pedido/detail-b")));
  await assertFails(
    getDoc(doc(firestore, "detalles_pedido/detail-owner-mismatch")),
  );
  await assertFails(
    getDoc(doc(firestore, "detalles_factura/invoice-detail-b")),
  );
  await assertFails(
    getDoc(doc(firestore, "detalles_factura/invoice-owner-mismatch")),
  );
  await assertSucceeds(
    getDocs(
      query(
        collection(firestore, "pedidos"),
        where("clienteId", "==", "client-a"),
      ),
    ),
  );
  await assertSucceeds(
    getDocs(
      query(
        collection(firestore, "usuarios"),
        where("authUid", "==", "uid-a"),
      ),
    ),
  );
  await assertSucceeds(
    getDocs(
      query(
        collection(firestore, "clientes"),
        where("authUid", "==", "uid-a"),
      ),
    ),
  );
  await assertFails(
    getDocs(
      query(
        collection(firestore, "clientes"),
        where("authUid", "==", "uid-b"),
      ),
    ),
  );
  await assertFails(
    getDocs(
      query(
        collection(firestore, "detalles_pedido"),
        where("pedidoId", "==", "order-a"),
      ),
    ),
  );
  await assertSucceeds(
    getDocs(
      query(
        collection(firestore, "detalles_pedido"),
        where("pedidoId", "==", "order-a"),
        where("clienteId", "==", "client-a"),
      ),
    ),
  );
  await assertFails(
    getDocs(
      query(
        collection(firestore, "detalles_pedido"),
        where("pedidoId", "==", "order-b"),
      ),
    ),
  );
  await assertSucceeds(
    getDocs(
      query(
        collection(firestore, "facturas"),
        where("clienteId", "==", "client-a"),
      ),
    ),
  );
  await assertFails(
    getDocs(
      query(
        collection(firestore, "detalles_factura"),
        where("facturaId", "==", "invoice-a"),
      ),
    ),
  );
  await assertSucceeds(
    getDocs(
      query(
        collection(firestore, "detalles_factura"),
        where("facturaId", "==", "invoice-a"),
        where("clienteId", "==", "client-a"),
      ),
    ),
  );
  await assertSucceeds(
    getDocs(
      query(
        collection(firestore, "entregas"),
        where("pedidoId", "==", "order-a"),
      ),
    ),
  );
  await assertFails(getDocs(collection(firestore, "pedidos")));
});

test("user_access solo permite lectura individual del UID propio", async () => {
  const firestore = customerDb();
  const ownAccess = doc(firestore, "user_access/uid-a");

  await assertSucceeds(getDoc(ownAccess));
  await assertFails(getDoc(doc(firestore, "user_access/uid-b")));
  await assertFails(getDocs(collection(firestore, "user_access")));
  await assertFails(
    setDoc(ownAccess, { userId: "another-profile", clientId: "client-b" }),
  );
  await assertFails(updateDoc(ownAccess, { clientId: "client-b" }));
  await assertFails(deleteDoc(ownAccess));

  const unauthenticated = environment.unauthenticatedContext().firestore();
  await assertFails(getDoc(doc(unauthenticated, "user_access/uid-a")));
});

test("el cliente puede actualizar datos permitidos, pero no el UID ni el rol", async () => {
  const firestore = customerDb();
  await assertSucceeds(
    updateDoc(doc(firestore, "usuarios/profile-a"), { nombre: "Ana" }),
  );
  await assertFails(
    updateDoc(doc(firestore, "usuarios/profile-a"), {
      rol: "administrador",
    }),
  );
  await assertFails(
    updateDoc(doc(firestore, "clientes/client-a"), { authUid: "uid-b" }),
  );
});

test("los clientes no pueden cambiar precios, stock ni estados de pago", async () => {
  const firestore = customerDb();
  await assertFails(
    updateDoc(doc(firestore, "productos/product-a"), { precio: 0.01 }),
  );
  await assertFails(
    updateDoc(doc(firestore, "stock/stock-a"), { cantidadDisponible: 999 }),
  );
  await assertFails(
    updateDoc(doc(firestore, "facturas/invoice-a"), { estado: "pagada" }),
  );
  await assertFails(
    updateDoc(doc(firestore, "pedidos/order-a"), { total: 0 }),
  );
  await assertFails(
    updateDoc(doc(firestore, "pedidos/order-a"), {
      estadoPago: "pagado",
    }),
  );
});

test("pedidos, detalles, facturas y entregas no aceptan escrituras directas", async () => {
  const client = customerDb();
  const admin = environment
    .authenticatedContext("admin-uid", {
      email_verified: true,
      admin: true,
    })
    .firestore();

  for (const firestore of [client, admin]) {
    await Promise.all([
      assertFails(
        setDoc(doc(firestore, "pedidos/direct-write"), {
          clienteId: "client-a",
          estado: "pendiente",
        }),
      ),
      assertFails(
        updateDoc(doc(firestore, "pedidos/order-a"), { estado: "entregado" }),
      ),
      assertFails(deleteDoc(doc(firestore, "pedidos/order-a"))),
      assertFails(
        setDoc(doc(firestore, "detalles_pedido/direct-write"), {
          clienteId: "client-a",
          pedidoId: "order-a",
        }),
      ),
      assertFails(
        updateDoc(doc(firestore, "detalles_pedido/detail-a"), {
          precioUnitario: 0,
        }),
      ),
      assertFails(deleteDoc(doc(firestore, "detalles_pedido/detail-a"))),
      assertFails(
        setDoc(doc(firestore, "facturas/direct-write"), {
          clienteId: "client-a",
          estado: "pagada",
        }),
      ),
      assertFails(
        updateDoc(doc(firestore, "facturas/invoice-a"), { estado: "pagada" }),
      ),
      assertFails(deleteDoc(doc(firestore, "facturas/invoice-a"))),
      assertFails(
        setDoc(doc(firestore, "detalles_factura/direct-write"), {
          clienteId: "client-a",
          facturaId: "invoice-a",
        }),
      ),
      assertFails(
        updateDoc(doc(firestore, "detalles_factura/invoice-detail-a"), {
          total: 0,
        }),
      ),
      assertFails(
        deleteDoc(doc(firestore, "detalles_factura/invoice-detail-a")),
      ),
      assertFails(
        setDoc(doc(firestore, "entregas/direct-write"), {
          pedidoId: "order-a",
          estado: "entregado",
        }),
      ),
      assertFails(
        updateDoc(doc(firestore, "entregas/delivery-a"), {
          estado: "entregado",
        }),
      ),
      assertFails(deleteDoc(doc(firestore, "entregas/delivery-a"))),
    ]);
  }
});

test("un administrador con custom claim puede modificar stock", async () => {
  const firestore = environment
    .authenticatedContext("admin-uid", {
      email_verified: true,
      admin: true,
    })
    .firestore();
  await assertSucceeds(getDoc(doc(firestore, "pedidos/order-b")));
  await assertSucceeds(getDoc(doc(firestore, "clientes/client-b")));
  await assertSucceeds(
    getDocs(
      query(
        collection(firestore, "detalles_pedido"),
        where("pedidoId", "==", "order-a"),
      ),
    ),
  );
  await assertSucceeds(
    getDocs(
      query(
        collection(firestore, "detalles_factura"),
        where("facturaId", "==", "invoice-a"),
      ),
    ),
  );
  await assertSucceeds(
    setDoc(doc(firestore, "productos/product-admin"), {
      nombre: "Producto administrativo",
      precio: 15,
      activo: true,
    }),
  );
  await assertSucceeds(
    setDoc(doc(firestore, "categorias/categoria-admin"), {
      nombre: "Categoría administrativa",
      activa: true,
    }),
  );
  await assertSucceeds(
    setDoc(doc(firestore, "metodos_pago/efectivo-admin"), {
      nombre: "Efectivo",
      tipo: "efectivo",
      activo: true,
    }),
  );
  await assertSucceeds(
    setDoc(doc(firestore, "_meta/seed"), { version: 1 }),
  );
  await assertSucceeds(
    setDoc(doc(firestore, "stock/stock-created"), {
      productoId: "product-a",
      cantidadDisponible: 4,
      cantidadReservada: 0,
      ultimaActualizacion: null,
    }),
  );
  await assertSucceeds(
    setDoc(doc(firestore, "stock/stock-legacy"), {
      productoId: "product-a",
      cantidadDisponible: 10,
      cantidadReservada: 0,
      ultimaActualizacion: null,
    }),
  );
  await assertSucceeds(
    updateDoc(doc(firestore, "stock/stock-a"), { cantidadDisponible: 12 }),
  );
  await assertFails(
    setDoc(doc(firestore, "stock/stock-negative"), {
      productoId: "product-a",
      cantidadDisponible: -1,
      cantidadReservada: 0,
      ultimaActualizacion: null,
    }),
  );
  await assertFails(
    setDoc(doc(firestore, "stock/stock-invalid-reservation"), {
      productoId: "product-a",
      cantidadDisponible: 1,
      cantidadReservada: 1,
      ultimaActualizacion: null,
    }),
  );
  await assertFails(
    updateDoc(doc(firestore, "stock/stock-a"), { cantidadDisponible: -1 }),
  );
  await assertFails(
    updateDoc(doc(firestore, "stock/stock-reserved"), {
      cantidadDisponible: 1,
    }),
  );
  await assertFails(
    updateDoc(doc(firestore, "stock/stock-a"), { cantidadReservada: 5 }),
  );
  await assertFails(
    deleteDoc(doc(firestore, "stock/stock-reserved")),
  );
  await assertSucceeds(deleteDoc(doc(firestore, "stock/stock-a")));
  await assertFails(
    setDoc(doc(firestore, "admin_allowlist/another-uid"), {
      authorizedAt: new Date(),
    }),
  );
});

test("un usuario común no accede a administración ni a datos privados ajenos", async () => {
  const firestore = customerDb();
  await assertFails(
    updateDoc(doc(firestore, "stock/stock-a"), { cantidadDisponible: 12 }),
  );
  await assertFails(getDoc(doc(firestore, "clientes/client-b")));
  await assertFails(getDoc(doc(firestore, "facturas/invoice-b")));
  await assertFails(getDoc(doc(firestore, "admin_allowlist/uid-a")));
});

test("una sesión no autenticada solo puede leer el catálogo público", async () => {
  const firestore = environment.unauthenticatedContext().firestore();
  await assertSucceeds(getDoc(doc(firestore, "productos/product-a")));
  await assertSucceeds(getDoc(doc(firestore, "categorias/categoria-a")));
  await assertSucceeds(getDoc(doc(firestore, "stock/stock-a")));
  await assertSucceeds(getDocs(collection(firestore, "productos")));
  await assertSucceeds(
    getDocs(
      query(
        collection(firestore, "productos"),
        where("categoriaId", "==", "panes"),
      ),
    ),
  );
  await assertSucceeds(getDocs(collection(firestore, "categorias")));
  await assertSucceeds(
    getDocs(
      query(
        collection(firestore, "stock"),
        where("productoId", "==", "product-a"),
      ),
    ),
  );
  await assertSucceeds(
    getDocs(
      query(
        collection(firestore, "metodos_pago"),
        where("activo", "==", true),
      ),
    ),
  );
  await assertFails(getDocs(collection(firestore, "metodos_pago")));
  await assertFails(getDoc(doc(firestore, "pedidos/order-a")));
  await assertFails(getDoc(doc(firestore, "usuarios/profile-a")));
});

test("un cliente puede mantener su dirección, pero no acceder a direcciones ajenas", async () => {
  const firestore = customerDb();
  const ownAddress = doc(firestore, "direcciones/address-a");
  await assertSucceeds(
    setDoc(ownAddress, {
      clienteId: "client-a",
      calle: "Calle de prueba",
      ciudad: "Ciudad de prueba",
      principal: true,
    }),
  );
  await assertSucceeds(updateDoc(ownAddress, { calle: "Calle actualizada" }));
  await assertSucceeds(getDoc(ownAddress));
  await assertSucceeds(
    getDocs(
      query(
        collection(firestore, "direcciones"),
        where("clienteId", "==", "client-a"),
        where("principal", "==", true),
      ),
    ),
  );
  await assertFails(
    getDocs(
      query(
        collection(firestore, "direcciones"),
        where("clienteId", "==", "client-b"),
      ),
    ),
  );
  await assertFails(
    setDoc(doc(firestore, "direcciones/address-b"), {
      clienteId: "client-b",
      calle: "Calle ajena",
      ciudad: "Ciudad de prueba",
    }),
  );
  await assertFails(getDoc(doc(firestore, "direcciones/address-b")));
  await assertSucceeds(deleteDoc(ownAddress));
});

test("una sesión no verificada conserva permisos limitados por ownership y rol", async () => {
  const firestore = environment
    .authenticatedContext("uid-a", { email_verified: false, admin: true })
    .firestore();
  await assertSucceeds(getDoc(doc(firestore, "pedidos/order-a")));
  await assertSucceeds(getDoc(doc(firestore, "clientes/client-a")));
  await assertSucceeds(
    setDoc(doc(firestore, "productos/unverified-admin-write"), {
      nombre: "Producto de prueba",
    }),
  );
});

test("el cliente no puede alterar el pago ni el monto de su pedido (solo lectura)", async () => {
  const firestore = customerDb();
  await assertFails(
    updateDoc(doc(firestore, "pedidos/order-a"), { "pago.estado": "approved" }),
  );
  await assertFails(
    updateDoc(doc(firestore, "pedidos/order-a"), { pago: { estado: "approved" } }),
  );
  await assertFails(updateDoc(doc(firestore, "pedidos/order-a"), { total: 1 }));
  await assertFails(updateDoc(doc(firestore, "pedidos/order-a"), { estado: "confirmado" }));
});

test("registro de pagos de Mercado Pago: inaccesible para clientes y administradores", async () => {
  const admin = environment
    .authenticatedContext("admin-uid", { email_verified: true, admin: true })
    .firestore();
  for (const firestore of [customerDb(), admin]) {
    await assertFails(getDoc(doc(firestore, "pagos_mercadopago/1001")));
    await assertFails(setDoc(doc(firestore, "pagos_mercadopago/1001"), { estado: "approved" }));
  }
});

test("auditoría: lectura solo administrativa y escrituras solo desde Functions", async () => {
  const admin = environment
    .authenticatedContext("admin-uid", { admin: true })
    .firestore();
  await assertFails(getDoc(doc(customerDb(), "auditoria/event-a")));
  await assertSucceeds(getDoc(doc(admin, "auditoria/event-a")));
  await assertFails(
    setDoc(doc(admin, "auditoria/client-write"), {
      accion: "falsificado",
    }),
  );
});

test("carritos: cada usuario accede solo al suyo y con formato válido", async () => {
  const mine = customerDb("uid-a");
  const items = [{ productId: "pan", quantity: 2 }];
  await assertSucceeds(
    setDoc(doc(mine, "carritos/uid-a"), { items, updatedAt: serverTimestamp() }),
  );
  await assertSucceeds(getDoc(doc(mine, "carritos/uid-a")));
  await assertSucceeds(deleteDoc(doc(mine, "carritos/uid-a")));

  await assertFails(
    setDoc(doc(mine, "carritos/uid-b"), { items, updatedAt: serverTimestamp() }),
  );
  await assertFails(getDoc(doc(customerDb("uid-b"), "carritos/uid-a")));
  await assertFails(getDocs(collection(mine, "carritos")));
  // campos extra o timestamp falsificado
  await assertFails(
    setDoc(doc(mine, "carritos/uid-a"), { items, updatedAt: serverTimestamp(), total: 1 }),
  );
  await assertFails(setDoc(doc(mine, "carritos/uid-a"), { items, updatedAt: new Date(0) }));
  await assertFails(
    setDoc(doc(mine, "carritos/uid-a"), {
      items: Array.from({ length: 31 }, () => items[0]),
      updatedAt: serverTimestamp(),
    }),
  );
});
