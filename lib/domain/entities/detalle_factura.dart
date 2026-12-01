import 'factura.dart';

class DetalleFactura extends Factura {
  const DetalleFactura({
    required super.id,
    required super.clienteId,
    required super.fecha,
    required this.facturaId,
    required this.productoId,
    required this.cantidad,
    required this.precioUnitario,
    super.subtotal,
    super.impuestos,
    super.descuento,
    super.total,
    super.estado,
    super.metodoPagoId,
  });

  final String facturaId;
  final String productoId;
  final int cantidad;
  final double precioUnitario;
}
