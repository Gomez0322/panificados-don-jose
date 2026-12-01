import '../entities.dart';

abstract interface class DireccionRepository {
  Future<Direccion?> obtenerPorId(String id);

  Future<List<Direccion>> obtenerPorCliente(String clienteId);

  Future<Direccion?> obtenerPrincipalPorCliente(String clienteId);

  Future<Direccion> guardar(Direccion direccion);

  Future<void> eliminar(String id);
}
