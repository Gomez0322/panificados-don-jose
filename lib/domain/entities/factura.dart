enum EstadoFactura { pendiente, pagada, anulada }

class Factura {
  const Factura({
    required this.id,
    required this.clienteId,
    required this.fecha,
    this.subtotal = 0,
    this.impuestos = 0,
    this.descuento = 0,
    this.total = 0,
    this.estado = EstadoFactura.pendiente,
    this.metodoPagoId,
  });

  final String id;
  final String clienteId;
  final DateTime fecha;
  final double subtotal;
  final double impuestos;
  final double descuento;
  final double total;
  final EstadoFactura estado;
  final String? metodoPagoId;
}
