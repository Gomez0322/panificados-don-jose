import 'package:don_jose/domain/entities.dart';
import 'package:don_jose/presentation/services/order_workflow_gateway.dart';

import '../in_memory/in_memory_pedido_repository.dart';

class FakeOrderWorkflowGateway implements OrderWorkflowGateway {
  FakeOrderWorkflowGateway(this._orders);

  final InMemoryPedidoRepository _orders;

  CheckoutPreference preference = const CheckoutPreference(
    preferenceId: 'pref-1',
    checkoutUrl:
        'https://www.mercadopago.com.ar/checkout/v1/redirect?pref_id=pref-1',
  );
  OrderWorkflowException? preferenceError;
  OrderWorkflowException? finalizeError;
  final List<String> preferenceRequests = [];
  final List<({String orderId, String methodId})> finalizedCheckouts = [];

  @override
  Future<String> crearPedido({
    required String addressId,
    required String idempotencyKey,
    required List<OrderItemInput> items,
  }) {
    throw UnsupportedError('Order creation is not used by this test fake.');
  }

  @override
  Future<void> finalizarCheckout({
    required String orderId,
    required String methodId,
  }) async {
    final error = finalizeError;
    if (error != null) throw error;
    finalizedCheckouts.add((orderId: orderId, methodId: methodId));
  }

  @override
  Future<CheckoutPreference> crearPreferenciaPago({
    required String orderId,
  }) async {
    preferenceRequests.add(orderId);
    final error = preferenceError;
    if (error != null) throw error;
    return preference;
  }

  @override
  Future<void> actualizarEstadoPedido({
    required String orderId,
    required String status,
  }) async {
    final order = await _orders.obtenerPorId(orderId);
    if (order == null) throw StateError('The test order does not exist.');
    await _orders.guardar(
      Pedido(
        id: order.id,
        clienteId: order.clienteId,
        fecha: order.fecha,
        estado: estadoPedidoDesdeWire(status),
        total: order.total,
        direccionId: order.direccionId,
        metodoPagoId: order.metodoPagoId,
        pago: order.pago,
        stockReservationActive: order.stockReservationActive,
        stockConsumed: order.stockConsumed,
        stockStatus: order.stockStatus,
      ),
    );
  }
}
