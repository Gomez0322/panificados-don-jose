import 'package:don_jose/domain/entities.dart';
import 'package:don_jose/domain/repositories.dart';

class InMemoryDetallePedidoRepository implements DetallePedidoRepository {
  final List<DetallePedido> _details = [];

  @override
  Future<DetallePedido?> obtenerPorId(String id) async {
    for (final detail in _details) {
      if (detail.id == id) return detail;
    }
    return null;
  }

  @override
  Future<List<DetallePedido>> obtenerPorPedido(String pedidoId) async {
    return _details.where((detail) => detail.pedidoId == pedidoId).toList();
  }

  @override
  Future<List<DetallePedido>> obtenerPorPedidoYCliente(
    String pedidoId,
    String clienteId,
  ) async {
    return _details
        .where(
          (detail) =>
              detail.pedidoId == pedidoId && detail.clienteId == clienteId,
        )
        .toList();
  }

  @override
  Future<List<DetallePedido>> obtenerPorProducto(String productoId) async {
    return _details.where((detail) => detail.productoId == productoId).toList();
  }

  @override
  Future<DetallePedido> guardar(DetallePedido detalle) async {
    _details.add(detalle);
    return detalle;
  }

  @override
  Future<void> eliminar(String id) async {
    _details.removeWhere((detail) => detail.id == id);
  }
}
