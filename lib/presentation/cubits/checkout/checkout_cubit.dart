import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../domain/entities.dart';
import '../../../domain/repositories.dart';
import '../../services/order_workflow_gateway.dart';
import '../../services/url_opener.dart';
import 'checkout_state.dart';

/// Orquesta el pago de una orden ya creada: Mercado Pago (Checkout Pro) o efectivo.
///
/// La fuente de verdad del resultado es Firestore (`pedidos/{id}.pago`), que
/// actualiza el webhook del backend; el estado que informa Mercado Pago en la
/// redirección de vuelta NO se usa para confirmar nada.
class CheckoutCubit extends Cubit<CheckoutState> {
  CheckoutCubit({
    required this._pedidos,
    required this._metodosPago,
    required this._workflow,
    required this._urlOpener,
  }) : super(const CheckoutState());

  final PedidoRepository _pedidos;
  final MetodoPagoRepository _metodosPago;
  final OrderWorkflowGateway _workflow;
  final UrlOpener _urlOpener;
  StreamSubscription<Pedido?>? _subscription;

  /// Estado del pago al iniciar el intento actual. Los snapshots que aún lo
  /// reflejan (p. ej. el rechazo del intento anterior) no deben pisar la UI.
  String? _attemptBaseline;

  /// Carga la orden y deja lista la pantalla de pago.
  Future<void> load(String orderId) async {
    emit(const CheckoutState(status: CheckoutStatus.loading));
    try {
      final order = await _pedidos.obtenerPorId(orderId);
      if (order == null) {
        emit(
          const CheckoutState(
            status: CheckoutStatus.failure,
            failure: CheckoutFailure.notFound,
          ),
        );
        return;
      }
      final cashId = await _cashMethodId();
      final resolved = _statusFor(order, awaiting: false);
      emit(
        CheckoutState(
          status: resolved ?? CheckoutStatus.ready,
          order: order,
          cashMethodId: cashId,
          paidInCash: order.pago?.metodo == MetodoPagoPedido.efectivo,
        ),
      );
    } on Object {
      emit(
        const CheckoutState(
          status: CheckoutStatus.failure,
          failure: CheckoutFailure.network,
        ),
      );
    }
  }

  void selectMethod(CheckoutMethod method) {
    if (!state.canRetry) return;
    emit(state.copyWith(method: method));
  }

  /// Inicia el pago con el método elegido.
  Future<void> pay() async {
    final order = state.order;
    if (order == null || !state.canRetry) return;
    if (state.method == CheckoutMethod.mercadoPago) {
      await _payWithMercadoPago(order);
    } else {
      await _payInCash(order);
    }
  }

  Future<void> _payWithMercadoPago(Pedido order) async {
    _attemptBaseline = _pagoKey(order);
    emit(state.copyWith(status: CheckoutStatus.processing, clearFailure: true));
    try {
      final preference = await _workflow.crearPreferenciaPago(
        orderId: order.id,
      );
      emit(state.copyWith(status: CheckoutStatus.redirecting));
      final opened = await _urlOpener.abrir(Uri.parse(preference.checkoutUrl));
      if (!opened) {
        emit(
          state.copyWith(
            status: CheckoutStatus.failure,
            failure: CheckoutFailure.unavailable,
          ),
        );
        return;
      }
      emit(state.copyWith(status: CheckoutStatus.awaitingConfirmation));
      _watch(order.id);
    } on OrderWorkflowException catch (error) {
      emit(
        state.copyWith(
          status: CheckoutStatus.failure,
          failure: _failureFor(error.code),
        ),
      );
    } on Object {
      emit(
        state.copyWith(
          status: CheckoutStatus.failure,
          failure: CheckoutFailure.generic,
        ),
      );
    }
  }

  Future<void> _payInCash(Pedido order) async {
    final cashId = state.cashMethodId;
    if (cashId == null) {
      emit(
        state.copyWith(
          status: CheckoutStatus.failure,
          failure: CheckoutFailure.unavailable,
        ),
      );
      return;
    }
    emit(state.copyWith(status: CheckoutStatus.processing, clearFailure: true));
    try {
      await _workflow.finalizarCheckout(orderId: order.id, methodId: cashId);
      emit(state.copyWith(status: CheckoutStatus.success, paidInCash: true));
    } on OrderWorkflowException catch (error) {
      emit(
        state.copyWith(
          status: CheckoutStatus.failure,
          failure: _failureFor(error.code),
        ),
      );
    } on Object {
      emit(
        state.copyWith(
          status: CheckoutStatus.failure,
          failure: CheckoutFailure.generic,
        ),
      );
    }
  }

  /// El usuario volvió a la app desde Mercado Pago (deep link). `result` es solo
  /// una pista de UI; se espera la confirmación real del backend vía Firestore.
  Future<void> resumeAfterReturn({
    required String orderId,
    required String result,
  }) async {
    if (state.order?.id != orderId) {
      final order = await _pedidos
          .obtenerPorId(orderId)
          .then<Pedido?>((value) => value, onError: (Object _) => null);
      if (order == null) {
        emit(
          const CheckoutState(
            status: CheckoutStatus.failure,
            failure: CheckoutFailure.notFound,
          ),
        );
        return;
      }
      emit(
        CheckoutState(
          status: CheckoutStatus.awaitingConfirmation,
          order: order,
          cashMethodId: await _cashMethodId(),
        ),
      );
    } else if (state.status != CheckoutStatus.success) {
      emit(state.copyWith(status: CheckoutStatus.awaitingConfirmation));
    }
    if (result == 'failure' &&
        state.status == CheckoutStatus.awaitingConfirmation) {
      emit(state.copyWith(status: CheckoutStatus.cancelled));
    }
    _watch(orderId);
  }

  /// Vuelve a la elección de método (reintento tras un rechazo o cancelación).
  void backToMethods() {
    if (state.order != null &&
        state.canRetry &&
        state.status != CheckoutStatus.ready) {
      emit(state.copyWith(status: CheckoutStatus.ready, clearFailure: true));
    }
  }

  /// El usuario abandona la espera sin pagar; puede reintentar.
  void cancelByUser() {
    final status = state.status;
    if (status == CheckoutStatus.awaitingConfirmation ||
        status == CheckoutStatus.pending) {
      emit(state.copyWith(status: CheckoutStatus.cancelled));
    }
  }

  void _watch(String orderId) {
    _subscription?.cancel();
    _subscription = _pedidos
        .observarPorId(orderId)
        .listen(_onOrder, onError: (Object _) {});
  }

  void _onOrder(Pedido? order) {
    if (order == null || isClosed || state.status == CheckoutStatus.success) {
      return;
    }
    final mapped = _statusFor(order, awaiting: true);
    if (mapped == null) return;
    final staleAttempt =
        mapped != CheckoutStatus.success &&
        order.estado != EstadoPedido.cancelado &&
        _pagoKey(order) == _attemptBaseline;
    if (staleAttempt) return;
    final current = state.status;
    final listening =
        current == CheckoutStatus.awaitingConfirmation ||
        current == CheckoutStatus.pending ||
        current == CheckoutStatus.rejected ||
        current == CheckoutStatus.cancelled;
    if (mapped == CheckoutStatus.success || listening) {
      emit(state.copyWith(status: mapped, order: order));
    }
  }

  String _pagoKey(Pedido order) =>
      '${order.pago?.estado.name}:${order.pago?.mpPaymentId}';

  /// Traduce la orden de Firestore a un estado de pantalla (`null` = sin cambios).
  CheckoutStatus? _statusFor(Pedido order, {required bool awaiting}) {
    final pago = order.pago;
    if (pago != null && pago.estado == EstadoPago.approved) {
      return CheckoutStatus.success;
    }
    if (order.estado == EstadoPedido.cancelado) return CheckoutStatus.cancelled;
    if (pago == null) return null;
    switch (pago.estado) {
      case EstadoPago.approved:
        return CheckoutStatus.success;
      case EstadoPago.rejected:
        return CheckoutStatus.rejected;
      case EstadoPago.cancelled:
      case EstadoPago.refunded:
        return CheckoutStatus.cancelled;
      case EstadoPago.pending:
        if (pago.metodo == MetodoPagoPedido.efectivo) {
          return CheckoutStatus.success;
        }
        if (pago.mpPaymentId != null) return CheckoutStatus.pending;
        return awaiting ? CheckoutStatus.awaitingConfirmation : null;
    }
  }

  Future<String?> _cashMethodId() async {
    try {
      final methods = await _metodosPago.obtenerActivos();
      for (final method in methods) {
        if (method.tipo == TipoMetodoPago.efectivo) return method.id;
      }
    } on Object {
      return null;
    }
    return null;
  }

  CheckoutFailure _failureFor(String code) {
    switch (code) {
      case 'unavailable':
      case 'deadline-exceeded':
        return CheckoutFailure.network;
      case 'failed-precondition':
        return CheckoutFailure.expired;
      case 'not-found':
        return CheckoutFailure.notFound;
      default:
        return CheckoutFailure.generic;
    }
  }

  @override
  Future<void> close() async {
    await _subscription?.cancel();
    return super.close();
  }
}
