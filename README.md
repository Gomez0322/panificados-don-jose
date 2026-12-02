# Panificados Don José

Aplicación Flutter para la gestión y venta de una panadería. El proyecto utiliza una arquitectura hexagonal, repositorios como puertos de dominio, adaptadores de Firestore, Cloud Functions para la lógica crítica (órdenes y pagos con Mercado Pago Checkout Pro) y Cubit para los estados de autenticación, carrito y checkout. Los tests usan repositorios en memoria.

## Casos de uso

### Clientes

- Consultar la pantalla de inicio de Panificados Don José.
- Ver el nombre y la identidad visual de la panadería.
- Consultar categorías y productos destacados.
- Navegar al catálogo completo mediante `Ver productos`.
- Buscar productos por nombre o descripción.
- Filtrar productos por categoría.
- Consultar el detalle, precio, descripción y stock de un producto.
- Seleccionar la cantidad y agregar productos al carrito.
- Consultar el carrito, cantidades, subtotales y total.
- Aumentar, reducir o eliminar productos del carrito.
- Registrarse con nombre, email Gmail y contraseña; el acceso se habilita después de verificar el correo.
- Migrar cuentas anteriores verificando el correo y definiendo una contraseña nueva; se conservan los perfiles y pedidos.
- Iniciar sesión con Firebase Authentication.
- Mantener el pedido durante la autenticación.
- Completar los datos de entrega.
- Pagar con Mercado Pago (Checkout Pro) o en efectivo.
- Volver a la app mediante deep link y ver la confirmación del pago en tiempo real.
- Confirmar el pedido y el pago.
- Consultar el pedido realizado y su factura.
- Ver y descargar la factura final en PDF.
- Consultar los pedidos propios desde `Mis pedidos`.
- Ver fecha, total, estado y cantidad de productos de cada compra.
- Consultar el seguimiento de una entrega, su dirección y hora estimada.

### Administradores

- Iniciar sesión con una cuenta administrativa.
- Acceder al dashboard protegido por rol.
- Consultar ventas del día, pedidos pendientes, poco stock y últimos pedidos.
- Gestionar productos: listar, buscar, crear, editar, activar, desactivar y eliminar.
- Gestionar categorías: listar, crear, editar, activar, desactivar y eliminar.
- Gestionar pedidos: filtrar pendientes, en preparación, enviados y entregados.
- Ver el detalle de un pedido, su cliente, productos, total y entrega.
- Gestionar clientes: listar, buscar y consultar sus datos.
- Consultar las direcciones y pedidos de cada cliente.
- Gestionar stock: consultar stock actual y mínimo, aumentar, disminuir o establecer cantidades.
- Cerrar sesión administrativa.

## Rutas principales

| Ruta | Pantalla | Acceso |
| --- | --- | --- |
| `/` | Inicio | Público |
| `/productos` | Catálogo de productos | Público |
| `/productos/:id` | Detalle de producto | Público |
| `/carrito` | Carrito | Público |
| `/login` | Inicio de sesión | Público |
| `/registro` | Registro | Público |
| `/confirmar-pedido` | Confirmación del pedido | Cliente autenticado |
| `/pago` | Pago | Cliente autenticado |
| `/pedido-realizado` | Pedido realizado y factura | Cliente autenticado |
| `/mis-pedidos` | Pedidos del cliente | Cliente autenticado |
| `/mis-pedidos/:id/seguimiento` | Seguimiento de entrega | Cliente autenticado |
| `/admin` | Dashboard administrativo | Administrador |
| `/admin/productos` | Gestión de productos | Administrador |
| `/admin/categorias` | Gestión de categorías | Administrador |
| `/admin/pedidos` | Gestión de pedidos | Administrador |
| `/admin/clientes` | Gestión de clientes | Administrador |
| `/admin/stock` | Gestión de stock | Administrador |

## Acceso administrativo

No se incluyen credenciales administrativas predeterminadas. La asignación de permisos administrativos se controla mediante `admin_allowlist/{uid}` y el custom claim `admin`, siempre del lado servidor.

La validación de usuarios exige que todos los emails terminen exactamente en `@gmail.com`.

## Desarrollo sin verificación de correo

`REQUIRE_EMAIL_VERIFICATION` es `false` por defecto. En Flutter se puede activar al compilar con `--dart-define=REQUIRE_EMAIL_VERIFICATION=true`; en Functions se configura en `functions/.env` con el mismo valor. Con `false`, el registro, el inicio de sesión, la restauración y las callables no envían ni requieren correo verificado. Firestore rules no usa este flag: se quitaron de las reglas los chequeos `email_verified`, por lo que un usuario autenticado se autoriza por ownership y un administrador por su custom claim `admin`. Mantené las reglas de producción para restringir datos y operaciones; no reemplaces esta autorización por `allow read, write: if true`. **Al desplegar las reglas, la verificación de email dejará de ser un requisito de seguridad en producción también**; volver a activar el flag de Flutter/Functions no restaura ese requisito en Firestore.

Desplegar las reglas actualizadas al proyecto real:

```powershell
firebase deploy --only firestore:rules --project panificadosdonjose-c867f
```

La app puede usar Auth/Firestore reales y Functions localmente. El emulador de Functions usa Firebase Admin SDK y puede escribir en el Firestore cloud si se ejecuta con el project ID real y credenciales ADC. Antes de iniciarlo:

```powershell
gcloud auth application-default login
gcloud config set project panificadosdonjose-c867f
Copy-Item functions\.env.example functions\.env
# Editá functions\.env; REQUIRE_EMAIL_VERIFICATION=false y el FUNCTIONS_BASE_URL del túnel si probarás webhooks.
$env:REQUIRE_EMAIL_VERIFICATION = "false"
Remove-Item Env:FIRESTORE_EMULATOR_HOST -ErrorAction SilentlyContinue
Remove-Item Env:FIREBASE_AUTH_EMULATOR_HOST -ErrorAction SilentlyContinue
Push-Location functions
npm run build
Pop-Location
firebase emulators:start --only functions --project panificadosdonjose-c867f
```

Dejá esa terminal activa. La cuenta de Google usada por ADC necesita permisos para leer/escribir Firestore y administrar usuarios de Firebase Authentication (para la vinculación y custom claims); si se usa una cuenta de servicio en vez de ADC, guardá el JSON fuera del repositorio y definí `GOOGLE_APPLICATION_CREDENTIALS` solo en la terminal local. Nunca subas claves de servicio, `.env` ni `.secret.local`. En PowerShell la asignación del ejemplo a `functions\.env` usa el archivo de parámetros del emulador; los valores sensibles de Mercado Pago deben ir en `functions\.secret.local`, no en `.env`.

En otra terminal, apuntá Flutter al emulador de Functions, manteniendo Auth y Firestore cloud:

```powershell
flutter run -d chrome --dart-define=USE_LOCAL_FUNCTIONS=true --dart-define=REQUIRE_EMAIL_VERIFICATION=false
```

El inicio de sesión de Chrome usa el proyecto real; `finalizeAccountProfile` y las callables de checkout usan `127.0.0.1:5001`. En Firebase Authentication verificá que esté habilitado Email/Password y que el dominio web esté autorizado. Para dar acceso administrativo, registrá primero la cuenta en la app, copiá su UID de Authentication, creá `admin_allowlist/{uid}` en el Firestore real mediante Console o un procedimiento confiable y cerrá/iniciá sesión. La siguiente ejecución de `finalizeAccountProfile` asignará el custom claim. El documento de allowlist solo necesita existir y no debe poder ser escrito por clientes. El checkout de Mercado Pago necesita token sandbox local (`functions/.secret.local`) y una URL HTTPS pública que exponga el emulador (por ejemplo, un túnel al puerto 5001 configurado en `FUNCTIONS_BASE_URL`) para recibir webhooks; una llamada callable local funciona sin Blaze, pero Mercado Pago no puede llamar a `localhost`. No despliegues Functions cloud mientras el proyecto permanezca en Spark.

### Chatbot Gemini en local

La callable `askChatbot` usa `gemini-3.5-flash-lite` cuando `GEMINI_API_KEY` está disponible en `functions/.env`. Si falta la clave o Gemini falla, devuelve la respuesta predefinida que calcula Flutter; si el emulador tampoco está disponible, Flutter usa esa misma respuesta localmente. El historial enviado se limita a los 10 mensajes recientes. No se despliega ninguna función para probarlo localmente.

En Git Bash, copiá la plantilla y completá la línea de clave solo en el archivo local ignorado por Git:

```bash
[ -f functions/.env ] || cp functions/.env.example functions/.env
# En functions/.env completá la línea existente como: GEMINI_API_KEY=tu_clave_de_gemini
cd functions
npm run build
cd ..
firebase emulators:start --only functions --project panificadosdonjose-c867f
```

En otra terminal Git Bash, ejecutá Flutter en Chrome:

```bash
flutter run -d chrome --dart-define=USE_LOCAL_FUNCTIONS=true --dart-define=REQUIRE_EMAIL_VERIFICATION=false
```

`GEMINI_API_KEY` no debe incluirse en commits, en Flutter ni en archivos compartidos. `functions/.env` está excluido de Git. Para probar el fallback, dejá `GEMINI_API_KEY` vacía o temporalmente quitá la línea del archivo y reiniciá el emulador; también se activa si la solicitud a Gemini falla.

## Migración de autenticación

Habilitá el proveedor Email/Password en Firebase Authentication. Con la verificación desactivada, `finalizeAccountProfile` puede vincular el perfil por email al UID de Authentication sin cambiar el identificador del documento y elimina el campo heredado `passwordHash` desde el servidor.

Antes de publicar esta versión, limpiá también los campos heredados de todas las cuentas que aún no hayan iniciado sesión. El script `functions/src/scripts/cleanupLegacyPasswords.ts` ofrece modo de prueba y exige confirmar explícitamente el proyecto para aplicar cambios. No lo ejecutes sobre producción sin revisar el proyecto, hacer una copia de seguridad y autorizar la operación. No se desplegaron Functions ni se modificaron datos de Firebase durante esta etapa.

## Seguridad de Firestore y pruebas locales

Las reglas de `firestore.rules` limitan los perfiles, pedidos, facturas, direcciones y entregas a su propietario autenticado, sin exigir email verificado. El cliente no puede escribir pedidos, detalles ni facturas, alterar precios o cambiar estados sensibles. El acceso administrativo requiere el custom claim `admin`; el rol guardado en un perfil heredado por sí solo no concede privilegios.

`finalizeAccountProfile` consulta `admin_allowlist/{uid}`, una colección que las reglas deniegan a todos los clientes. Solamente un operador de confianza, mediante Console o Admin SDK, debe agregar allí el UID autorizado; no cargues documentos basándote únicamente en el rol heredado. La callable asigna el custom claim y el cliente actualiza el token. Los datos de historial existentes se conservan; la callable vincula el perfil, elimina `passwordHash` y rechaza UID o mapeos que ya pertenezcan a otros perfiles.

Las callables `createOrder`, `finalizeCheckout` y `updateOrderStatus` sustituyen las escrituras sensibles del cliente. El servidor obtiene precios y stock de Firestore y reserva existencias al crear la orden. La máquina de estados usa `pendiente_pago → pagado → en_preparacion → listo → entregado`, con cancelación desde los estados no terminales; acepta los nombres históricos al leer datos anteriores. El webhook de Mercado Pago aplica `pagado` una sola vez. Al entrar en `en_preparacion`, Functions descuenta la cantidad disponible y libera la reserva en una transacción; si se cancela después, reintegra el stock en otra transacción. Los pedidos antiguos que aún llegan a `entregado` con reserva se consumen como compatibilidad. El estado del pago no se confirma desde Flutter y el cliente no puede escribir pedidos o stock.

Cada transición de pedido, evento de pago, movimiento automático de stock y vinculación/cambio de rol escribe una entrada en `auditoria` dentro de la misma transacción. Functions es el único escritor y las reglas permiten leerla solo a administradores; el dashboard muestra los últimos 20 eventos en vivo. En **Gestionar pedidos** y **Mis pedidos** el estado y la situación del stock también se actualizan en vivo.

Para validar con datos de prueba, instalá Node.js 22 (coincide con `functions/package.json`) y un JDK 11 o superior; se recomienda Temurin JDK 21 LTS en Windows. Definí `JAVA_HOME` con la carpeta de instalación, agregá `%JAVA_HOME%\bin` al `Path` y abrí una terminal nueva de VS Code. Verificá con `java -version` y `node --version`, y luego ejecutá desde `functions/`:

```powershell
npm run test:emulator
```

Este comando prueba las reglas y callables con `demo-donjose`; no despliega ni accede al proyecto de producción. Sin JDK no se pueden ejecutar las pruebas de reglas ni las callables en el emulador.

### Entornos de la app Flutter

La app usa por defecto Firebase en la nube con las opciones de `lib/firebase_options.dart`. Para Web/Chrome hay tres modos explícitos; no combines los dos `dart-define`:

- **Nube/producción (predeterminado):** Auth, Firestore y Functions usan el proyecto de las opciones de Firebase.
- **Emuladores completos:** Auth (`9099`), Firestore (`8085`) y Functions (`5001`) usan emuladores locales. En una terminal, iniciá los tres con el mismo project ID que `firebase_options.dart` y ejecutá Flutter en otra:

  ```powershell
  cd functions
  npm run build
  cd ..
  firebase emulators:start --config firebase.local.json --only auth,firestore,functions --project panificadosdonjose-c867f
  ```

  En una segunda terminal:

  ```powershell
  flutter run -d chrome --dart-define=USE_EMULATORS=true
  ```

  Los usuarios, perfiles y catálogo de este modo son datos locales de prueba; la app siembra el catálogo al iniciar y selecciona `127.0.0.1` para Chrome. `firestore.rules.local` es deliberadamente permisivo y solo debe usarse con emuladores: no lo despliegues.
  Los usuarios y los datos de este modo son locales. El comportamiento de verificación lo controla `REQUIRE_EMAIL_VERIFICATION` tanto en Flutter como en `functions/.env`.
- **Híbrido de Functions:** `flutter run -d chrome --dart-define=USE_LOCAL_FUNCTIONS=true` conecta solo Functions al emulador; Auth y Firestore siguen en la nube. Úsalo únicamente cuando quieras probar deliberadamente Functions contra esos datos reales. El emulador de Functions puede acceder a servicios cloud si no está conectado a sus emuladores; un pago en sandbox no evita que se creen órdenes de prueba en Firestore.

Si `finalizeAccountProfile` no está disponible, los modos locales permiten continuar solo con errores de callable conocidos y registran el motivo en debug; la cuenta aún necesita un perfil existente en Firestore para iniciar sesión. No uses `USE_LOCAL_FUNCTIONS` como sustituto del modo de emuladores para probar datos aislados.

Para probar un administrador local, registrá una cuenta en el emulador, copiá su UID desde Emulator UI (`http://127.0.0.1:4000`) y agregá `admin_allowlist/{uid}` en el Firestore Emulator. Volvé a iniciar sesión para que `finalizeAccountProfile` asigne el claim administrativo local. Esto no cambia Authentication ni Firestore de producción.

Para validar el checkout con callbacks y webhooks desde Mercado Pago, usá preferentemente un proyecto de staging con Functions accesibles públicamente y `MP_USE_SANDBOX=true`; Mercado Pago no puede llamar a un emulador limitado a `127.0.0.1`. Ver [docs/MERCADOPAGO.md](./docs/MERCADOPAGO.md) para el flujo sandbox.

Las reglas desplegadas no pudieron leerse con la versión instalada de Firebase CLI; por lo tanto, siguen siendo desconocidas. Revisalas en Firebase Console o mediante un mecanismo autorizado y comparalas con `firestore.rules` antes de cualquier despliegue. Esta etapa no publicó reglas ni funciones.

## Arquitectura

El proyecto sigue una arquitectura hexagonal:

- **Dominio:** entidades y contratos abstractos de repositorio, sin dependencias de Flutter o persistencia.
- **Aplicación:** router y contenedor de inyección de dependencias.
- **Datos:** adaptadores concretos para Firestore; los tests usan repositorios en memoria.
- **Presentación:** pantallas, Cubits y servicios de interfaz.
- **Pruebas:** validación de autenticación, Cubits, repositorios, dashboard y navegación.

### Árbol de carpetas y archivos

```text
lib/
├── main.dart                                      # Punto de entrada; configura dependencias y ejecuta la app.
├── app/
│   ├── di/
│   │   └── service_locator.dart                   # Registra repositorios, servicios y Cubits en GetIt.
│   └── router/
│       └── app_router.dart                         # Define rutas públicas, de cliente y administrativas.
├── domain/
│   ├── entities.dart                               # Exporta todas las entidades del dominio.
│   ├── entities/                                   # Modelos puros del negocio.
│   │   ├── categoria.dart                          # Categoría de productos.
│   │   ├── cliente.dart                            # Datos de un cliente.
│   │   ├── detalle_factura.dart                    # Detalle relacionado con una factura.
│   │   ├── detalle_pedido.dart                     # Línea de un pedido.
│   │   ├── direccion.dart                          # Dirección de entrega.
│   │   ├── entrega.dart                            # Estado y datos de una entrega.
│   │   ├── factura.dart                            # Factura de una compra.
│   │   ├── metodo_pago.dart                        # Métodos de pago disponibles.
│   │   ├── pedido.dart                             # Pedido y estado del pedido.
│   │   ├── producto.dart                           # Producto de la panadería.
│   │   ├── stock.dart                              # Existencias y reservas de un producto.
│   │   └── usuario.dart                            # Usuario y rol de acceso.
│   ├── repositories.dart                            # Exporta contratos de repositorio.
│   └── repositories/                               # Puertos de persistencia del dominio.
│       ├── categoria_repository.dart               # Contrato CRUD de categorías.
│       ├── cliente_repository.dart                 # Contrato CRUD y consultas de clientes.
│       ├── detalle_factura_repository.dart         # Contrato de detalles de factura.
│       ├── detalle_pedido_repository.dart          # Contrato de detalles por pedido o producto.
│       ├── direccion_repository.dart               # Contrato de direcciones por cliente.
│       ├── entrega_repository.dart                 # Contrato de entregas por pedido o repartidor.
│       ├── factura_repository.dart                 # Contrato de facturas por cliente o estado.
│       ├── metodo_pago_repository.dart             # Contrato de métodos de pago.
│       ├── pedido_repository.dart                  # Contrato de pedidos por cliente, estado o listado total.
│       ├── producto_repository.dart                # Contrato CRUD y consultas de productos.
│       ├── stock_repository.dart                   # Contrato de existencias por producto.
│       └── usuario_repository.dart                 # Contrato CRUD y búsqueda de usuarios.
├── data/
│   └── repositories/                               # Adaptadores concretos de datos en memoria.
│       ├── in_memory_catalog_data.dart             # Datos iniciales de categorías, productos y stock.
│       ├── in_memory_categoria_repository.dart    # Implementación en memoria de categorías.
│       ├── in_memory_cliente_repository.dart       # Implementación en memoria de clientes.
│       ├── in_memory_detalle_pedido_repository.dart# Implementación en memoria de detalles de pedido.
│       ├── in_memory_direccion_repository.dart     # Implementación en memoria de direcciones.
│       ├── in_memory_entrega_repository.dart       # Implementación en memoria de entregas.
│       ├── in_memory_factura_repository.dart       # Implementación en memoria de facturas.
│       ├── in_memory_metodo_pago_repository.dart   # Implementación en memoria de métodos de pago.
│       ├── in_memory_pedido_repository.dart        # Implementación en memoria de pedidos.
│       ├── in_memory_producto_repository.dart      # Implementación en memoria de productos.
│       ├── in_memory_stock_repository.dart         # Implementación en memoria de stock.
│       └── in_memory_usuario_repository.dart       # Usuarios en memoria y administrador demo.
├── presentation/
│   ├── cubits/                                     # Gestión de estados compartidos con flutter_bloc.
│   │   ├── auth/
│   │   │   ├── auth_cubit.dart                     # Login, registro, loading, éxito y error.
│   │   │   └── auth_state.dart                     # Estados y usuario autenticado.
│   │   └── cart/
│   │       ├── cart_cubit.dart                     # Altas, bajas, cantidades y limpieza del carrito.
│   │       └── cart_state.dart                     # Líneas, cantidades, total e ítems.
│   ├── pages/                                      # Pantallas y formularios.
│   │   ├── home_page.dart                          # Inicio, marca, categorías, destacados y accesos.
│   │   ├── products_page.dart                      # Catálogo con búsqueda, filtros y stock.
│   │   ├── product_detail_page.dart                # Detalle, cantidad y agregado al carrito.
│   │   ├── cart_page.dart                          # Productos, subtotales y checkout.
│   │   ├── login_page.dart                         # Formulario de inicio de sesión.
│   │   ├── register_page.dart                      # Formulario de creación de cuenta.
│   │   ├── order_confirmation_page.dart            # Cliente, entrega, productos y pago.
│   │   ├── payment_page.dart                       # Elección de método y estados del pago (CheckoutCubit).
│   │   ├── checkout_result_page.dart               # Destino del deep link de retorno de Mercado Pago.
│   │   ├── order_completed_page.dart               # Pedido realizado, factura y PDF.
│   │   ├── my_orders_page.dart                     # Historial de compras del cliente.
│   │   ├── delivery_tracking_page.dart             # Seguimiento y hora estimada.
│   │   ├── admin_dashboard_page.dart               # Resumen administrativo.
│   │   ├── admin_products_page.dart                # CRUD de productos.
│   │   ├── admin_categories_page.dart              # CRUD de categorías.
│   │   ├── admin_orders_page.dart                  # Filtros y detalle de pedidos.
│   │   ├── admin_clients_page.dart                 # Búsqueda, detalle e historial de clientes.
│   │   └── admin_stock_page.dart                   # Consulta y actualización de stock.
│   └── services/
│       ├── auth_service.dart                       # Sesión, rol y validación de emails Gmail.
│       └── cart_service.dart                       # Líneas y cantidades del carrito.
└──
test/
├── widget_test.dart                                # Inicio, navegación a productos y carrito.
├── auth_service_test.dart                           # Registro, login, duplicados y dominio Gmail.
├── admin_dashboard_test.dart                       # Login y carga del dashboard administrativo.
├── categoria_repository_test.dart                  # Crear, editar y eliminar categorías.
└── cubits_test.dart                                 # Pruebas de AuthCubit y CartCubit.
```

## Configuración principal

- `pubspec.yaml`: dependencias Flutter, `flutter_bloc`, `get_it`, `go_router`, `url_launcher`, `pdf` y `printing`.
- `analysis_options.yaml`: reglas de análisis y lint.
- `android/`: configuración y proyecto nativo Android generado por Flutter.
- `ios/`: configuración y proyecto nativo iOS generado por Flutter.
- `linux/`: configuración del runner Linux.
- `macos/`: configuración y proyecto nativo macOS.
- `web/`: aplicación web, manifiesto e iconos.
- `windows/`: configuración del runner Windows.

## Estado de persistencia

Todo se persiste en Firestore. Los pedidos, facturas y entregas son de solo lectura para el cliente: los escribe únicamente el backend (Admin SDK). El carrito se guarda por usuario en `carritos/{uid}` (solo ids y cantidades) y el backend lo vacía de forma atómica al confirmar la orden. Ver `docs/MERCADOPAGO.md` para el flujo de pagos, la configuración de secretos y la prueba en Sandbox.

## Verificación

```text
flutter analyze
flutter test
```

Ambos comandos deben finalizar correctamente antes de integrar nuevos cambios.

# panificados-don-jose
