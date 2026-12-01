process.env.FUNCTIONS_EMULATOR ??= "true";
process.env.FIREBASE_AUTH_EMULATOR_HOST ??= "127.0.0.1:9099";
process.env.FIRESTORE_EMULATOR_HOST ??= "127.0.0.1:8085";
process.env.FUNCTIONS_EMULATOR_HOST ??= "127.0.0.1:5001";

const assert = require("node:assert/strict");
const { after, test } = require("node:test");
const { initializeApp } = require("firebase-admin/app");
const { getAuth } = require("firebase-admin/auth");
const { Timestamp, getFirestore } = require("firebase-admin/firestore");
const {
  deleteApp,
  initializeApp: initializeClientApp,
} = require("firebase/app");
const {
  connectAuthEmulator,
  getAuth: getClientAuth,
  signInWithEmailAndPassword,
  signOut,
} = require("firebase/auth");
const {
  connectFunctionsEmulator,
  getFunctions,
  httpsCallable,
} = require("firebase/functions");

const projectId = "demo-donjose";
process.env.GCLOUD_PROJECT ??= projectId;
const adminApp = initializeApp({ projectId }, "callable-test-admin");
const adminAuth = getAuth(adminApp);
const adminDb = getFirestore(adminApp);
const { expirePendingOrderReservations } = require("../lib/index.js");
const clientApp = initializeClientApp(
  {
    apiKey: "emulator-api-key",
    authDomain: "localhost",
    projectId,
  },
  "callable-test-client",
);
const clientAuth = getClientAuth(clientApp);
connectAuthEmulator(
  clientAuth,
  `http://${process.env.FIREBASE_AUTH_EMULATOR_HOST}`,
  {
  disableWarnings: true,
  },
);
const functions = getFunctions(clientApp);
const [functionsHost, functionsPort] =
  process.env.FUNCTIONS_EMULATOR_HOST.split(":");
connectFunctionsEmulator(functions, functionsHost, Number(functionsPort));

function callable(name) {
  return httpsCallable(functions, name);
}

async function createClientIdentity(email, password, emailVerified = true) {
  const user = await adminAuth.createUser({ email, password, emailVerified });
  await signInWithEmailAndPassword(clientAuth, email, password);
  return user;
}

async function createOrderFixture(suffix) {
  const email = `checkout-${suffix}@example.test`;
  const clientId = `checkout-client-${suffix}`;
  const password = "password-checkout-123";
  await signOut(clientAuth).catch(() => {});
  const user = await createClientIdentity(email, password);
  await adminDb.collection("clientes").doc(clientId).set({
    nombre: "Cliente de checkout",
    email,
    emailNormalizado: email,
  });
  await callable("finalizeAccountProfile")();

  const addressId = `checkout-address-${suffix}`;
  const productId = `checkout-product-${suffix}`;
  await adminDb.collection("direcciones").doc(addressId).set({
    clienteId: clientId,
    calle: "Calle de checkout",
    ciudad: "Ciudad de checkout",
  });
  await adminDb.collection("productos").doc(productId).set({
    nombre: "Producto de checkout",
    precio: 4.5,
    activo: true,
  });
  await adminDb.collection("stock").doc(`checkout-stock-${suffix}`).set({
    productoId: productId,
    cantidadDisponible: 12,
    cantidadReservada: 0,
  });

  const idempotencyKey = `request-${suffix}-idempotency`;
  const response = await callable("createOrder")({
    addressId,
    idempotencyKey,
    items: [{ productId, quantity: 2 }],
  });
  return {
    addressId,
    clientId,
    email,
    idempotencyKey,
    orderId: response.data.id,
    password,
    productId,
    stockId: `checkout-stock-${suffix}`,
    uid: user.uid,
  };
}

async function signInAsAdmin(suffix) {
  await signOut(clientAuth).catch(() => {});
  const email = `workflow-admin-${suffix}@example.test`;
  const password = "password-admin-123";
  const user = await adminAuth.createUser({
    email,
    password,
    emailVerified: false,
  });
  await adminDb.collection("usuarios").doc(`workflow-admin-${suffix}`).set({
    nombre: "Administrador de prueba",
    email,
    emailNormalizado: email,
    rol: "administrador",
  });
  await adminDb.collection("admin_allowlist").doc(user.uid).set({
    authorizedAt: new Date(),
  });
  await signInWithEmailAndPassword(clientAuth, email, password);
  await callable("finalizeAccountProfile")();
  await clientAuth.currentUser.getIdToken(true);
  const profile = await adminDb.collection("usuarios").doc(`workflow-admin-${suffix}`).get();
  assert.equal(profile.get("authUid"), user.uid);
  assert.equal(profile.get("emailNormalizado"), email);
  assert.equal(profile.get("activo"), true);
  assert.equal(profile.get("rol"), "administrador");
  const audit = await adminDb
    .collection("auditoria")
    .where("actorUid", "==", user.uid)
    .get();
  assert.ok(audit.docs.some((event) => event.get("accion") === "perfil.vinculado"));
  assert.ok(audit.docs.some((event) => event.get("accion") === "perfil.rol_sincronizado"));
  return { email, password, uid: user.uid };
}

after(async () => {
  await signOut(clientAuth).catch(() => {});
  await adminApp.delete();
  await deleteApp(clientApp);
});

test("finalizeAccountProfile rechaza anónimos y vincula no verificados por defecto", async () => {
  await signOut(clientAuth);
  await assert.rejects(callable("finalizeAccountProfile")(), {
    code: "functions/unauthenticated",
  });

  const suffix = Date.now();
  const legacyEmail = `legacy-${suffix}@example.test`;
  const legacyUserId = `legacy-user-${suffix}`;
  const legacyClientId = `legacy-client-${suffix}`;
  const orderId = `legacy-order-${suffix}`;

  await adminDb.collection("usuarios").doc(legacyUserId).set({
    nombre: "Cuenta heredada",
    email: `  ${legacyEmail.toUpperCase()}  `,
    rol: "vendedor",
    passwordHash: "legacy-secret-not-logged",
  });
  await adminDb.collection("clientes").doc(legacyClientId).set({
    nombre: "Cuenta heredada",
    email: `  ${legacyEmail.toUpperCase()}  `,
    passwordHash: "legacy-secret-not-logged",
  });
  await adminDb.collection("pedidos").doc(orderId).set({
    clienteId: legacyClientId,
    total: 12,
    estado: "pendiente",
  });
  await adminDb.collection("direcciones").doc(`address-${suffix}`).set({
    clienteId: legacyClientId,
    calle: "Calle de prueba",
    ciudad: "Ciudad de prueba",
  });
  await adminDb.collection("productos").doc(`product-${suffix}`).set({
    nombre: "Producto de prueba",
    precio: 5.25,
    activo: true,
  });
  await adminDb.collection("stock").doc(`stock-${suffix}`).set({
    productoId: `product-${suffix}`,
    cantidadDisponible: 10,
    cantidadReservada: 0,
  });
  await adminDb.collection("metodos_pago").doc(`cash-${suffix}`).set({
    nombre: "Efectivo",
    tipo: "efectivo",
    activo: true,
  });

  const legacyUser = await createClientIdentity(
    legacyEmail,
    "password-test-123",
    true,
  );
  const finalized = await callable("finalizeAccountProfile")();
  assert.equal(finalized.data.userId, legacyUserId);
  assert.equal(finalized.data.clientId, legacyClientId);
  const userDoc = await adminDb.collection("usuarios").doc(legacyUserId).get();
  const clientDoc = await adminDb.collection("clientes").doc(legacyClientId).get();
  assert.equal(userDoc.get("authUid"), legacyUser.uid);
  assert.equal(userDoc.get("email"), legacyEmail);
  assert.equal(userDoc.get("emailNormalizado"), legacyEmail);
  assert.equal(userDoc.get("activo"), true);
  assert.equal(userDoc.get("passwordHash"), undefined);
  assert.equal(clientDoc.get("authUid"), legacyUser.uid);
  assert.equal(clientDoc.get("email"), legacyEmail);
  assert.equal(clientDoc.get("emailNormalizado"), legacyEmail);
  assert.equal(clientDoc.get("activo"), true);
  assert.equal(clientDoc.get("passwordHash"), undefined);
  const profileAudit = await adminDb
    .collection("auditoria")
    .where("actorUid", "==", legacyUser.uid)
    .get();
  assert.ok(profileAudit.docs.some((event) => event.get("accion") === "perfil.vinculado"));
  assert.equal((await adminDb.collection("pedidos").doc(orderId).get()).get("total"), 12);
  assert.equal(
    (await adminDb.collection("user_access").doc(legacyUser.uid).get()).get(
      "clientId",
    ),
    legacyClientId,
  );

  const createdOrder = await callable("createOrder")({
    addressId: `address-${suffix}`,
    idempotencyKey: `legacy-create-order-${suffix}`,
    items: [{ productId: `product-${suffix}`, quantity: 2, price: 0.01 }],
  });
  assert.equal(createdOrder.data.total, 10.5);
  const createdOrderId = createdOrder.data.id;
  assert.deepEqual(
    (await adminDb.collection("pedidos").doc(createdOrderId).get()).get(
      "direccionSnapshot",
    ),
    {
      calle: "Calle de prueba",
      numero: null,
      ciudad: "Ciudad de prueba",
      provincia: null,
      codigoPostal: null,
      referencia: null,
    },
  );
  await adminDb.collection("direcciones").doc(`address-${suffix}`).update({
    calle: "Calle actualizada",
    ciudad: "Ciudad actualizada",
  });
  assert.equal(
    (
      await adminDb
        .collection("detalles_pedido")
        .doc(`${createdOrderId}-detalle-0`)
        .get()
    ).get("precioUnitario"),
    5.25,
  );
  await callable("finalizeCheckout")({
    orderId: createdOrderId,
    methodId: `cash-${suffix}`,
  });
  assert.deepEqual(
    (
      await adminDb
        .collection("entregas")
        .doc(`entrega-${createdOrderId}`)
        .get()
    ).get("direccionSnapshot"),
    {
      calle: "Calle de prueba",
      numero: null,
      ciudad: "Ciudad de prueba",
      provincia: null,
      codigoPostal: null,
      referencia: null,
    },
  );
  assert.equal(
    (
      await adminDb
        .collection("facturas")
        .doc(`factura-${createdOrderId}`)
        .get()
    ).get("estado"),
    "pendiente",
  );
  assert.equal(
    (await adminDb.collection("stock").doc(`stock-${suffix}`).get()).get(
      "cantidadReservada",
    ),
    2,
  );

  await signOut(clientAuth);
  const unverifiedEmail = `unverified-${suffix}@example.test`;
  const unverifiedClientId = `unverified-client-${suffix}`;
  const unverifiedUser = await createClientIdentity(
    unverifiedEmail,
    "password-test-456",
    false,
  );
  await adminDb.collection("clientes").doc(unverifiedClientId).set({
    nombre: "Cuenta local sin verificar",
    email: unverifiedEmail,
    emailNormalizado: unverifiedEmail,
  });
  const unverifiedProfile = await callable("finalizeAccountProfile")();
  assert.equal(unverifiedProfile.data.clientId, unverifiedClientId);
  assert.equal(
    (
      await adminDb.collection("clientes").doc(unverifiedClientId).get()
    ).get("authUid"),
    unverifiedUser.uid,
  );

  await signOut(clientAuth);
  const conflictEmail = `conflict-${suffix}@example.test`;
  await adminDb.collection("clientes").doc(`conflict-client-${suffix}`).set({
    nombre: "Otro usuario",
    email: conflictEmail,
    emailNormalizado: conflictEmail,
    authUid: "different-uid",
  });
  await createClientIdentity(conflictEmail, "password-test-789", true);
  await assert.rejects(callable("finalizeAccountProfile")(), {
    code: "functions/already-exists",
  });
});

test("solo una cuenta con custom claim admin modifica estados y operaciones administrativas", async () => {
  const suffix = Date.now();
  const orderId = `admin-order-${suffix}`;
  const normalEmail = `normal-${suffix}@example.test`;
  await adminDb.collection("pedidos").doc(orderId).set({
    clienteId: "client-test",
    estado: "pendiente",
    total: 20,
  });

  await signOut(clientAuth);
  await createClientIdentity(normalEmail, "password-test-234", true);
  await assert.rejects(
    callable("updateOrderStatus")({ orderId, status: "enviado" }),
    { code: "functions/permission-denied" },
  );

  await signOut(clientAuth);
  const adminEmail = `admin-${suffix}@example.test`;
  const adminUser = await adminAuth.createUser({
    email: adminEmail,
    password: "password-test-345",
    emailVerified: true,
  });
  await adminDb.collection("usuarios").doc(`admin-profile-${suffix}`).set({
    nombre: "Administrador de prueba",
    email: adminEmail,
    emailNormalizado: adminEmail,
    rol: "administrador",
  });
  await adminDb.collection("admin_allowlist").doc(adminUser.uid).set({
    authorizedAt: new Date(),
  });
  await signInWithEmailAndPassword(clientAuth, adminEmail, "password-test-345");
  await callable("finalizeAccountProfile")();
  await clientAuth.currentUser.getIdToken(true);
  await assert.rejects(
    callable("updateOrderStatus")({ orderId, status: "enviado" }),
    { code: "functions/failed-precondition" },
  );
  await callable("updateOrderStatus")({ orderId, status: "confirmado" });
  assert.equal(
    (await adminDb.collection("pedidos").doc(orderId).get()).get("estado"),
    "pagado",
  );
  assert.equal(
    (await adminAuth.getUser(adminUser.uid)).customClaims.admin,
    true,
  );
});

test("un rol administrativo heredado no concede privilegios sin allowlist confiable", async () => {
  const suffix = Date.now();
  const email = `legacy-admin-${suffix}@example.test`;
  const user = await adminAuth.createUser({
    email,
    password: "password-test-678",
    emailVerified: true,
  });
  await adminDb.collection("usuarios").doc(`legacy-admin-profile-${suffix}`).set({
    nombre: "Rol heredado no verificado",
    email,
    emailNormalizado: email,
    rol: "administrador",
  });

  await signOut(clientAuth);
  await signInWithEmailAndPassword(clientAuth, email, "password-test-678");
  await callable("finalizeAccountProfile")();

  assert.notEqual((await adminAuth.getUser(user.uid)).customClaims?.admin, true);
  assert.equal(
    (
      await adminDb
        .collection("usuarios")
        .doc(`legacy-admin-profile-${suffix}`)
        .get()
    ).get("rol"),
    "vendedor",
  );
});

test("una vinculación existente no puede reasignarse a otro perfil", async () => {
  const suffix = Date.now();
  const email = `access-conflict-${suffix}@example.test`;
  const user = await adminAuth.createUser({
    email,
    password: "password-test-789",
    emailVerified: true,
  });
  await adminDb.collection("user_access").doc(user.uid).set({
    userId: "another-user-profile",
    clientId: "another-client-profile",
  });

  await signOut(clientAuth);
  await signInWithEmailAndPassword(clientAuth, email, "password-test-789");
  await assert.rejects(callable("finalizeAccountProfile")(), {
    code: "functions/already-exists",
  });
  assert.equal(
    (
      await adminDb
        .collection("user_access")
        .doc(user.uid)
        .get()
    ).get("clientId"),
    "another-client-profile",
  );
});

test("createOrder devuelve el mismo pedido en reintentos concurrentes", async () => {
  const fixture = await createOrderFixture(`idempotent-${Date.now()}`);
  const request = {
    addressId: fixture.addressId,
    idempotencyKey: fixture.idempotencyKey,
    items: [{ productId: fixture.productId, quantity: 2 }],
  };
  const results = await Promise.all([
    callable("createOrder")(request),
    callable("createOrder")(request),
  ]);
  assert.equal(results[0].data.id, fixture.orderId);
  assert.equal(results[1].data.id, fixture.orderId);
  assert.equal(
    (await adminDb.collection("stock").doc(fixture.stockId).get()).get(
      "cantidadReservada",
    ),
    2,
  );

  await assert.rejects(
    callable("createOrder")({
      ...request,
      items: [{ productId: fixture.productId, quantity: 3 }],
    }),
    { code: "functions/failed-precondition" },
  );
  assert.equal(
    (await adminDb.collection("stock").doc(fixture.stockId).get()).get(
      "cantidadReservada",
    ),
    2,
  );

  const separateRequest = await callable("createOrder")({
    ...request,
    idempotencyKey: `${fixture.idempotencyKey}-second`,
  });
  assert.notEqual(separateRequest.data.id, fixture.orderId);
  assert.equal(
    (await adminDb.collection("stock").doc(fixture.stockId).get()).get(
      "cantidadReservada",
    ),
    4,
  );

  const otherUser = await createOrderFixture(
    `idempotent-other-${Date.now()}`,
  );
  const sameKeyForOtherUser = await callable("createOrder")({
    addressId: otherUser.addressId,
    idempotencyKey: fixture.idempotencyKey,
    items: [{ productId: otherUser.productId, quantity: 2 }],
  });
  assert.notEqual(sameKeyForOtherUser.data.id, fixture.orderId);
  assert.equal(
    (await adminDb.collection("stock").doc(otherUser.stockId).get()).get(
      "cantidadReservada",
    ),
    4,
  );
});

test("el vencimiento rechaza checkout expirado y libera la reserva una sola vez", async () => {
  const fixture = await createOrderFixture(`expiry-${Date.now()}`);
  const methodId = `expiry-cash-${Date.now()}`;
  await adminDb.collection("metodos_pago").doc(methodId).set({
    nombre: "Efectivo",
    tipo: "efectivo",
    activo: true,
  });
  await adminDb.collection("pedidos").doc(fixture.orderId).update({
    expiresAt: Timestamp.fromMillis(Date.now() - 1000),
  });

  await assert.rejects(
    callable("finalizeCheckout")({
      orderId: fixture.orderId,
      methodId,
    }),
    { code: "functions/failed-precondition" },
  );
  const expirations = await Promise.all([
    callable("expireOrderReservation")({ orderId: fixture.orderId }),
    callable("expireOrderReservation")({ orderId: fixture.orderId }),
  ]);
  assert.equal(
    expirations.filter((result) => result.data.expired === true).length,
    1,
  );
  assert.equal(
    expirations.filter((result) => result.data.expired === false).length,
    1,
  );
  assert.equal(
    (await adminDb.collection("pedidos").doc(fixture.orderId).get()).get(
      "motivoCancelacion",
    ),
    "reserva_expirada",
  );
  assert.equal(
    (await adminDb.collection("stock").doc(fixture.stockId).get()).get(
      "cantidadReservada",
    ),
    0,
  );

  const repeated = await callable("expireOrderReservation")({
    orderId: fixture.orderId,
  });
  assert.equal(repeated.data.expired, false);
  assert.equal(
    (await adminDb.collection("stock").doc(fixture.stockId).get()).get(
      "cantidadReservada",
    ),
    0,
  );
});

test("el vencimiento no libera pedidos con checkout finalizado", async () => {
  const fixture = await createOrderFixture(`checkout-finalized-${Date.now()}`);
  const methodId = `finalized-cash-${Date.now()}`;
  await adminDb.collection("metodos_pago").doc(methodId).set({
    nombre: "Efectivo",
    tipo: "efectivo",
    activo: true,
  });
  await callable("finalizeCheckout")({
    orderId: fixture.orderId,
    methodId,
  });
  await adminDb.collection("pedidos").doc(fixture.orderId).update({
    expiresAt: Timestamp.fromMillis(Date.now() - 1000),
  });
  await expirePendingOrderReservations.run({
    scheduleTime: new Date().toISOString(),
  });

  const result = await callable("expireOrderReservation")({
    orderId: fixture.orderId,
  });
  assert.equal(result.data.expired, false);
  assert.equal(
    (await adminDb.collection("pedidos").doc(fixture.orderId).get()).get(
      "metodoPagoId",
    ),
    methodId,
  );
  assert.equal(
    (await adminDb.collection("stock").doc(fixture.stockId).get()).get(
      "cantidadReservada",
    ),
    2,
  );
});

test("la tarea programada vence pedidos elegibles usando la consulta indexada", async () => {
  const fixture = await createOrderFixture(`scheduled-expiry-${Date.now()}`);
  await adminDb.collection("pedidos").doc(fixture.orderId).update({
    expiresAt: Timestamp.fromMillis(Date.now() - 1000),
  });

  await expirePendingOrderReservations.run({
    scheduleTime: new Date().toISOString(),
  });

  const order = await adminDb.collection("pedidos").doc(fixture.orderId).get();
  const stock = await adminDb.collection("stock").doc(fixture.stockId).get();
  assert.equal(order.get("estado"), "cancelado");
  assert.equal(order.get("motivoCancelacion"), "reserva_expirada");
  assert.equal(stock.get("cantidadReservada"), 0);
});

test("las transiciones administrativas son secuenciales y consumen stock al entregar", async () => {
  const fixture = await createOrderFixture(`transitions-${Date.now()}`);
  const admin = await signInAsAdmin(`transitions-${Date.now()}`);
  await assert.rejects(
    callable("updateOrderStatus")({
      orderId: fixture.orderId,
      status: "preparado",
    }),
    { code: "functions/failed-precondition" },
  );
  await callable("updateOrderStatus")({
    orderId: fixture.orderId,
    status: "confirmado",
  });

  await signOut(clientAuth);
  await signInWithEmailAndPassword(
    clientAuth,
    fixture.email,
    fixture.password,
  );
  await adminDb.collection("pedidos").doc(fixture.orderId).update({
    expiresAt: Timestamp.fromMillis(Date.now() - 1000),
  });
  await expirePendingOrderReservations.run({
    scheduleTime: new Date().toISOString(),
  });
  const expiryAfterConfirmation = await callable("expireOrderReservation")({
    orderId: fixture.orderId,
  });
  assert.equal(expiryAfterConfirmation.data.expired, false);
  assert.equal(
    (await adminDb.collection("stock").doc(fixture.stockId).get()).get(
      "cantidadReservada",
    ),
    2,
  );

  await signOut(clientAuth);
  await signInWithEmailAndPassword(clientAuth, admin.email, admin.password);
  await clientAuth.currentUser.getIdToken(true);
  for (const status of ["preparado", "enviado", "entregado"]) {
    await callable("updateOrderStatus")({
      orderId: fixture.orderId,
      status,
    });
  }
  const finalOrder = await adminDb
    .collection("pedidos")
    .doc(fixture.orderId)
    .get();
  assert.equal(finalOrder.get("estado"), "entregado");
  assert.equal(finalOrder.get("stockReservationActive"), false);
  await assert.rejects(
    callable("updateOrderStatus")({
      orderId: fixture.orderId,
      status: "preparado",
    }),
    { code: "functions/failed-precondition" },
  );
  const stock = await adminDb.collection("stock").doc(fixture.stockId).get();
  assert.equal(stock.get("cantidadDisponible"), 10);
  assert.equal(stock.get("cantidadReservada"), 0);
});

test("cancelar un pedido libera la reserva sin duplicar la liberación", async () => {
  const suffix = `cancel-${Date.now()}`;
  const states = {
    pendiente: [],
    confirmado: ["confirmado"],
    preparado: ["confirmado", "preparado"],
    enviado: ["confirmado", "preparado", "enviado"],
  };
  const fixtures = [];
  for (const state of Object.keys(states)) {
    fixtures.push(await createOrderFixture(`${suffix}-${state}`));
  }
  await signInAsAdmin(suffix);

  for (const [index, fixture] of fixtures.entries()) {
    for (const status of states[Object.keys(states)[index]]) {
      await callable("updateOrderStatus")({
        orderId: fixture.orderId,
        status,
      });
    }
    await callable("updateOrderStatus")({
      orderId: fixture.orderId,
      status: "cancelado",
    });
    await callable("updateOrderStatus")({
      orderId: fixture.orderId,
      status: "cancelado",
    });

    const order = await adminDb.collection("pedidos").doc(fixture.orderId).get();
    const stock = await adminDb.collection("stock").doc(fixture.stockId).get();
    assert.equal(order.get("estado"), "cancelado");
    assert.equal(order.get("stockReservationActive"), false);
    assert.equal(stock.get("cantidadReservada"), 0);
    assert.equal(stock.get("cantidadDisponible"), 12);
  }
});
