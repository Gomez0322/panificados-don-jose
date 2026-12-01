import '../entities.dart';

/// Los pedidos son de SOLO LECTURA para el cliente: los crea y actualiza el
/// backend (Cloud Functions / webhook), por eso no hay `guardar` ni `eliminar`.
abstract interface class PedidoRepository {
  Future<Pedido?> obtenerPorId(String id);

  Future<List<Pedido>> obtenerTodos();

  Future<List<Pedido>> obtenerPorCliente(String clienteId);

  Future<List<Pedido>> obtenerPorEstado(EstadoPedido estado);

  Stream<List<Pedido>> observarTodos();

  /// Emite el pedido en tiempo real; `null` si no existe.
  Stream<Pedido?> observarPorId(String id);

  Stream<List<Pedido>> observarPorCliente(String clienteId);
}
