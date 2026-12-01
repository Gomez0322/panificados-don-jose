import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart' show debugPrint, kDebugMode;

class OrderItemInput {
  const OrderItemInput({required this.productId, required this.quantity});

  final String productId;
  final int quantity;

  Map<String, Object> toMap() => {'productId': productId, 'quantity': quantity};
}

/// Preferencia de Checkout Pro creada por el backend.
class CheckoutPreference {
  const CheckoutPreference({
    required this.preferenceId,
    required this.checkoutUrl,
  });

  final String preferenceId;
  final String checkoutUrl;

  /// Solo acepta URLs https de Mercado Pago/Mercado Libre (defensa en profundidad:
  /// la app nunca abre una URL arbitraria recibida de la red).
  static CheckoutPreference? tryParse(Object? data) {
    if (data is! Map) return null;
    final id = data['preferenceId'];
    final url = data['checkoutUrl'];
    if (id is! String || url is! String) return null;
    final uri = Uri.tryParse(url);
    if (uri == null || uri.scheme != 'https') return null;
    final host = uri.host.toLowerCase();
    if (!host.contains('mercadopago') && !host.contains('mercadolibre')) {
      return null;
    }
    return CheckoutPreference(preferenceId: id, checkoutUrl: url);
  }
}

class OrderWorkflowException implements Exception {
  const OrderWorkflowException(this.code);

  final String code;
}

abstract interface class OrderWorkflowGateway {
  Future<String> crearPedido({
    required String addressId,
    required String idempotencyKey,
    required List<OrderItemInput> items,
  });

  Future<void> finalizarCheckout({
    required String orderId,
    required String methodId,
  });

  Future<void> actualizarEstadoPedido({
    required String orderId,
    required String status,
  });

  /// Crea (o recupera) la preferencia de Checkout Pro de una orden. Los montos
  /// los calcula el backend desde Firestore.
  Future<CheckoutPreference> crearPreferenciaPago({required String orderId});
}

class FirebaseOrderWorkflowGateway implements OrderWorkflowGateway {
  FirebaseOrderWorkflowGateway(this._functions);

  final FirebaseFunctions _functions;

  @override
  Future<String> crearPedido({
    required String addressId,
    required String idempotencyKey,
    required List<OrderItemInput> items,
  }) async {
    try {
      final result = await _functions.httpsCallable('createOrder').call({
        'addressId': addressId,
        'idempotencyKey': idempotencyKey,
        'items': items.map((item) => item.toMap()).toList(),
      });
      final data = result.data;
      if (data is Map && data['id'] is String) return data['id'] as String;
      throw const OrderWorkflowException('invalid-response');
    } on FirebaseFunctionsException catch (error) {
      throw _workflowException('createOrder', error);
    }
  }

  @override
  Future<void> finalizarCheckout({
    required String orderId,
    required String methodId,
  }) async {
    try {
      await _functions.httpsCallable('finalizeCheckout').call({
        'orderId': orderId,
        'methodId': methodId,
      });
    } on FirebaseFunctionsException catch (error) {
      throw _workflowException('finalizeCheckout', error);
    }
  }

  @override
  Future<void> actualizarEstadoPedido({
    required String orderId,
    required String status,
  }) async {
    try {
      await _functions.httpsCallable('updateOrderStatus').call({
        'orderId': orderId,
        'status': status,
      });
    } on FirebaseFunctionsException catch (error) {
      throw _workflowException('updateOrderStatus', error);
    }
  }

  @override
  Future<CheckoutPreference> crearPreferenciaPago({
    required String orderId,
  }) async {
    try {
      final result = await _functions
          .httpsCallable('createPaymentPreference')
          .call({'orderId': orderId});
      final preference = CheckoutPreference.tryParse(result.data);
      if (preference == null) {
        throw const OrderWorkflowException('invalid-response');
      }
      return preference;
    } on FirebaseFunctionsException catch (error) {
      throw _workflowException('createPaymentPreference', error);
    }
  }

  OrderWorkflowException _workflowException(
    String operation,
    FirebaseFunctionsException error,
  ) {
    if (kDebugMode) {
      debugPrint(
        'FirebaseOrderWorkflowGateway.$operation failed: '
        'code=${error.code}, message=${error.message}, details=${error.details}',
      );
    }
    return OrderWorkflowException(error.code);
  }
}
