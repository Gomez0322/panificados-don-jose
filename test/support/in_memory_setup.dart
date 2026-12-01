import 'package:don_jose/app/di/service_locator.dart';
import 'package:don_jose/data/seed/catalog_seeder.dart';
import 'package:don_jose/domain/repositories.dart';
import 'package:don_jose/presentation/services/auth_gateway.dart';
import 'package:don_jose/presentation/services/order_workflow_gateway.dart';
import 'package:don_jose/presentation/services/support_chatbot_gateway.dart';

import 'fakes/fake_auth_gateway.dart';
import 'fakes/fake_catalog_seeder.dart';
import 'fakes/fake_order_workflow_gateway.dart';
import 'in_memory/in_memory_cart_repository.dart';
import 'in_memory/in_memory_audit_log_repository.dart';
import 'in_memory/in_memory_categoria_repository.dart';
import 'in_memory/in_memory_cliente_repository.dart';
import 'in_memory/in_memory_detalle_pedido_repository.dart';
import 'in_memory/in_memory_direccion_repository.dart';
import 'in_memory/in_memory_entrega_repository.dart';
import 'in_memory/in_memory_factura_repository.dart';
import 'in_memory/in_memory_metodo_pago_repository.dart';
import 'in_memory/in_memory_pedido_repository.dart';
import 'in_memory/in_memory_producto_repository.dart';
import 'in_memory/in_memory_stock_repository.dart';
import 'in_memory/in_memory_usuario_repository.dart';

/// Los tests no tienen Firebase, así que registran repositorios falsos en memoria
/// ANTES de llamar a configureDependencies() (que solo registra lo que falte).
void registrarRepositoriosEnMemoria() {
  void registrar<T extends Object>(T Function() factory) {
    if (!getIt.isRegistered<T>()) getIt.registerLazySingleton<T>(factory);
  }

  registrar<ProductoRepository>(InMemoryProductoRepository.new);
  registrar<CategoriaRepository>(InMemoryCategoriaRepository.new);
  registrar<StockRepository>(InMemoryStockRepository.new);
  registrar<PedidoRepository>(InMemoryPedidoRepository.new);
  registrar<DetallePedidoRepository>(InMemoryDetallePedidoRepository.new);
  registrar<FacturaRepository>(InMemoryFacturaRepository.new);
  registrar<UsuarioRepository>(InMemoryUsuarioRepository.new);
  registrar<ClienteRepository>(InMemoryClienteRepository.new);
  registrar<DireccionRepository>(InMemoryDireccionRepository.new);
  registrar<EntregaRepository>(InMemoryEntregaRepository.new);
  registrar<MetodoPagoRepository>(InMemoryMetodoPagoRepository.new);
  registrar<CartRepository>(InMemoryCartRepository.new);
  registrar<AuditLogRepository>(InMemoryAuditLogRepository.new);
  registrar<AuthGateway>(
    () => fakeAuthGatewayFor(
      users: getIt(),
      clients: getIt(),
      includeAdmin: true,
    ),
  );
  registrar<CatalogSeeder>(FakeCatalogSeeder.new);
  registrar<OrderWorkflowGateway>(
    () => FakeOrderWorkflowGateway(
      getIt<PedidoRepository>() as InMemoryPedidoRepository,
    ),
  );
  registrar<SupportChatbotGateway>(_FakeSupportChatbotGateway.new);
}

class _FakeSupportChatbotGateway implements SupportChatbotGateway {
  @override
  Future<String> responder({
    required String message,
    required List<SupportChatbotHistoryEntry> history,
    required String fallbackResponse,
  }) async => fallbackResponse;
}
