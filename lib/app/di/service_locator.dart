import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:get_it/get_it.dart';

import '../../data/repositories/firestore_cart_repository.dart';
import '../../data/repositories/firestore_audit_log_repository.dart';
import '../../data/repositories/firestore_categoria_repository.dart';
import '../../data/repositories/firestore_cliente_repository.dart';
import '../../data/repositories/firestore_detalle_factura_repository.dart';
import '../../data/repositories/firestore_detalle_pedido_repository.dart';
import '../../data/repositories/firestore_direccion_repository.dart';
import '../../data/repositories/firestore_entrega_repository.dart';
import '../../data/repositories/firestore_factura_repository.dart';
import '../../data/repositories/firestore_metodo_pago_repository.dart';
import '../../data/repositories/firestore_pedido_repository.dart';
import '../../data/repositories/firestore_producto_repository.dart';
import '../../data/repositories/firestore_stock_repository.dart';
import '../../data/repositories/firestore_usuario_repository.dart';
import '../../data/seed/catalog_seeder.dart';
import '../../data/seed/firestore_seeder.dart';
import '../../domain/repositories.dart';
import '../../presentation/services/cart_service.dart';
import '../../presentation/services/auth_service.dart';
import '../../presentation/services/auth_gateway.dart';
import '../../presentation/services/firebase_auth_gateway.dart';
import '../../presentation/services/order_workflow_gateway.dart';
import '../../presentation/services/support_chatbot_gateway.dart';
import '../../presentation/cubits/auth/auth_cubit.dart';
import '../../presentation/cubits/cart/cart_cubit.dart';
import '../../presentation/cubits/checkout/checkout_cubit.dart';
import '../../presentation/services/url_opener.dart';

final getIt = GetIt.instance;

void _singleton<T extends Object>(T Function() factory) {
  if (!getIt.isRegistered<T>()) getIt.registerLazySingleton<T>(factory);
}

void configureDependencies({
  bool allowUnavailableProfileFinalization = false,
  bool requireEmailVerification = false,
}) {
  // Solo registra lo que falte: los tests pueden registrar repos falsos antes.
  _singleton<ProductoRepository>(FirestoreProductoRepository.new);
  _singleton<CategoriaRepository>(FirestoreCategoriaRepository.new);
  _singleton<StockRepository>(FirestoreStockRepository.new);
  _singleton<PedidoRepository>(FirestorePedidoRepository.new);
  _singleton<DetallePedidoRepository>(FirestoreDetallePedidoRepository.new);
  _singleton<FacturaRepository>(FirestoreFacturaRepository.new);
  _singleton<DetalleFacturaRepository>(FirestoreDetalleFacturaRepository.new);
  _singleton<UsuarioRepository>(FirestoreUsuarioRepository.new);
  _singleton<ClienteRepository>(FirestoreClienteRepository.new);
  _singleton<DireccionRepository>(FirestoreDireccionRepository.new);
  _singleton<EntregaRepository>(FirestoreEntregaRepository.new);
  _singleton<MetodoPagoRepository>(FirestoreMetodoPagoRepository.new);
  _singleton<CartRepository>(FirestoreCartRepository.new);
  _singleton<AuditLogRepository>(FirestoreAuditLogRepository.new);
  _singleton<UrlOpener>(() => const UrlLauncherOpener());
  _singleton<CatalogSeeder>(
    () => FirestoreSeeder(
      FirebaseFirestore.instance,
      getIt(),
      getIt(),
      getIt(),
      getIt(),
    ),
  );
  _singleton<AuthGateway>(
    () => FirebaseAuthGateway(
      FirebaseAuth.instance,
      FirebaseFunctions.instance,
      allowUnavailableProfileFinalization: allowUnavailableProfileFinalization,
    ),
  );
  _singleton<OrderWorkflowGateway>(
    () => FirebaseOrderWorkflowGateway(FirebaseFunctions.instance),
  );
  _singleton<SupportChatbotGateway>(
    () => FirebaseSupportChatbotGateway(FirebaseFunctions.instance),
  );
  _singleton<AuthService>(
    () => AuthService(
      getIt(),
      getIt(),
      getIt(),
      requireEmailVerification: requireEmailVerification,
    ),
  );
  _singleton<CartService>(CartService.new);
  if (!getIt.isRegistered<AuthCubit>()) {
    getIt.registerFactory<AuthCubit>(() => AuthCubit(getIt()));
  }
  if (!getIt.isRegistered<CartCubit>()) {
    getIt.registerFactory<CartCubit>(
      () => CartCubit(
        getIt(),
        repository: getIt<CartRepository>(),
        productos: getIt<ProductoRepository>(),
      ),
    );
  }
  if (!getIt.isRegistered<CheckoutCubit>()) {
    getIt.registerFactory<CheckoutCubit>(
      () => CheckoutCubit(
        pedidos: getIt(),
        metodosPago: getIt(),
        workflow: getIt(),
        urlOpener: getIt(),
      ),
    );
  }
}
