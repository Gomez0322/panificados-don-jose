import 'package:don_jose/domain/entities.dart';
import 'package:don_jose/domain/repositories.dart';

class InMemoryEntregaRepository implements EntregaRepository {
  final List<Entrega> _deliveries = [];

  @override
  Future<Entrega?> obtenerPorId(String id) async {
    for (final delivery in _deliveries) {
      if (delivery.id == id) return delivery;
    }
    return null;
  }

  @override
  Future<Entrega?> obtenerPorPedido(String pedidoId) async {
    for (final delivery in _deliveries) {
      if (delivery.pedidoId == pedidoId) return delivery;
    }
    return null;
  }

  @override
  Future<List<Entrega>> obtenerPorRepartidor(String repartidorId) async {
    return _deliveries
        .where((delivery) => delivery.repartidorId == repartidorId)
        .toList();
  }

  @override
  Future<Entrega> guardar(Entrega entrega) async {
    _deliveries.removeWhere((delivery) => delivery.id == entrega.id);
    _deliveries.add(entrega);
    return entrega;
  }

  @override
  Future<void> eliminar(String id) async =>
      _deliveries.removeWhere((delivery) => delivery.id == id);
}
