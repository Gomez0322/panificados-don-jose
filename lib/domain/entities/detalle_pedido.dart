import 'pedido.dart';

class DetallePedido extends Pedido {
  const DetallePedido({
    required super.id,
    required super.clienteId,
    required super.fecha,
    required this.pedidoId,
    required this.productoId,
    required this.cantidad,
    required this.precioUnitario,
    super.estado,
    super.total,
    super.direccionId,
    super.metodoPagoId,
  });

  final String pedidoId;
  final String productoId;
  final int cantidad;
  final double precioUnitario;
}
