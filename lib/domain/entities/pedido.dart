import 'pago_pedido.dart';

enum EstadoPedido {
  pendiente,
  confirmado,
  preparado,
  enviado,
  entregado,
  cancelado,
}

EstadoPedido estadoPedidoDesdeWire(Object? value) => switch (value) {
  'pendiente_pago' || 'pendiente' => EstadoPedido.pendiente,
  'pagado' || 'confirmado' => EstadoPedido.confirmado,
  'en_preparacion' || 'preparado' => EstadoPedido.preparado,
  'listo' || 'enviado' => EstadoPedido.enviado,
  'entregado' => EstadoPedido.entregado,
  'cancelado' => EstadoPedido.cancelado,
  _ => EstadoPedido.pendiente,
};

extension EstadoPedidoWire on EstadoPedido {
  String get wireValue => switch (this) {
    EstadoPedido.pendiente => 'pendiente_pago',
    EstadoPedido.confirmado => 'pagado',
    EstadoPedido.preparado => 'en_preparacion',
    EstadoPedido.enviado => 'listo',
    EstadoPedido.entregado => 'entregado',
    EstadoPedido.cancelado => 'cancelado',
  };

  List<String> get storedValues => switch (this) {
    EstadoPedido.pendiente => ['pendiente_pago', 'pendiente'],
    EstadoPedido.confirmado => ['pagado', 'confirmado'],
    EstadoPedido.preparado => ['en_preparacion', 'preparado'],
    EstadoPedido.enviado => ['listo', 'enviado'],
    EstadoPedido.entregado => ['entregado'],
    EstadoPedido.cancelado => ['cancelado'],
  };

  String get label => switch (this) {
    EstadoPedido.pendiente => 'Pendiente de pago',
    EstadoPedido.confirmado => 'Pagado',
    EstadoPedido.preparado => 'En preparación',
    EstadoPedido.enviado => 'Listo',
    EstadoPedido.entregado => 'Entregado',
    EstadoPedido.cancelado => 'Cancelado',
  };
}

class Pedido {
  const Pedido({
    required this.id,
    required this.clienteId,
    required this.fecha,
    this.estado = EstadoPedido.pendiente,
    this.total = 0,
    this.direccionId,
    this.metodoPagoId,
    this.pago,
    this.stockReservationActive = false,
    this.stockConsumed = false,
    this.stockStatus,
  });

  final String id;
  final String clienteId;
  final DateTime fecha;
  final EstadoPedido estado;
  final double total;
  final String? direccionId;
  final String? metodoPagoId;
  final bool stockReservationActive;
  final bool stockConsumed;
  final String? stockStatus;

  /// Datos del pago; `null` mientras el cliente no eligió cómo pagar.
  final PagoPedido? pago;

  String get stockStatusLabel {
    if (stockConsumed) return 'Stock descontado';
    if (stockReservationActive) return 'Stock reservado';
    return switch (stockStatus) {
      'reintegrado' => 'Stock reintegrado',
      'reserva_liberada' => 'Reserva de stock liberada',
      _ => 'Sin descuento de stock',
    };
  }
}
