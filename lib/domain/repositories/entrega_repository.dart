import '../entities.dart';

abstract interface class EntregaRepository {
  Future<Entrega?> obtenerPorId(String id);

  Future<Entrega?> obtenerPorPedido(String pedidoId);

  Future<List<Entrega>> obtenerPorRepartidor(String repartidorId);

  Future<Entrega> guardar(Entrega entrega);

  Future<void> eliminar(String id);
}
