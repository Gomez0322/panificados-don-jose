import '../../../domain/entities.dart';

enum CheckoutMethod { mercadoPago, efectivo }

enum CheckoutStatus {
  initial,
  loading,

  /// Orden cargada, el usuario elige cómo pagar.
  ready,

  /// Creando la preferencia o confirmando el efectivo.
  processing,

  /// Abriendo Mercado Pago.
  redirecting,

  /// Esperando que el webhook confirme el pago (Firestore en tiempo real).
  awaitingConfirmation,

  /// Pago aprobado (o efectivo registrado).
  success,

  /// Pago en revisión / pendiente de acreditación.
  pending,
  rejected,

  /// El usuario canceló, volvió sin pagar o la reserva venció.
  cancelled,
  failure,
}

enum CheckoutFailure { network, unavailable, notFound, expired, generic }

class CheckoutState {
  const CheckoutState({
    this.status = CheckoutStatus.initial,
    this.order,
    this.method = CheckoutMethod.mercadoPago,
    this.cashMethodId,
    this.failure,
    this.paidInCash = false,
  });

  final CheckoutStatus status;
  final Pedido? order;
  final CheckoutMethod method;
  final String? cashMethodId;
  final CheckoutFailure? failure;
  final bool paidInCash;

  bool get isBusy =>
      status == CheckoutStatus.loading ||
      status == CheckoutStatus.processing ||
      status == CheckoutStatus.redirecting;

  bool get canRetry =>
      order != null &&
      (status == CheckoutStatus.ready ||
          status == CheckoutStatus.rejected ||
          status == CheckoutStatus.cancelled ||
          status == CheckoutStatus.failure);

  CheckoutState copyWith({
    CheckoutStatus? status,
    Pedido? order,
    CheckoutMethod? method,
    String? cashMethodId,
    CheckoutFailure? failure,
    bool clearFailure = false,
    bool? paidInCash,
  }) {
    return CheckoutState(
      status: status ?? this.status,
      order: order ?? this.order,
      method: method ?? this.method,
      cashMethodId: cashMethodId ?? this.cashMethodId,
      failure: clearFailure ? null : (failure ?? this.failure),
      paidInCash: paidInCash ?? this.paidInCash,
    );
  }
}
