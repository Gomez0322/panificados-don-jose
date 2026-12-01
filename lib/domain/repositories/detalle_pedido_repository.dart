import '../entities.dart';

abstract interface class DetallePedidoRepository {
  Future<DetallePedido?> obtenerPorId(String id);

  Future<List<DetallePedido>> obtenerPorPedido(String pedidoId);

  Future<List<DetallePedido>> obtenerPorPedidoYCliente(
    String pedidoId,
    String clienteId,
  );

  Future<List<DetallePedido>> obtenerPorProducto(String productoId);

  Future<DetallePedido> guardar(DetallePedido detalle);

  Future<void> eliminar(String id);
}
