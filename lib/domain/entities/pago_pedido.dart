/// Cómo se paga una orden.
enum MetodoPagoPedido { mercadopago, efectivo }

/// Estado del pago de una orden. Lo escribe únicamente el backend
/// (webhook de Mercado Pago / Cloud Functions); el cliente solo lo lee.
enum EstadoPago { pending, approved, rejected, cancelled, refunded }

class PagoPedido {
  const PagoPedido({
    required this.metodo,
    required this.estado,
    this.monto = 0,
    this.mpPaymentId,
    this.mpStatusDetail,
    this.requiereRevision = false,
  });

  final MetodoPagoPedido metodo;
  final EstadoPago estado;
  final double monto;
  final String? mpPaymentId;
  final String? mpStatusDetail;
  final bool requiereRevision;

  bool get aprobado => estado == EstadoPago.approved;
}
