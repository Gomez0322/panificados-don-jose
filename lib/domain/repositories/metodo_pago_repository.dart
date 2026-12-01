import '../entities.dart';

abstract interface class MetodoPagoRepository {
  Future<MetodoPago?> obtenerPorId(String id);

  Future<List<MetodoPago>> obtenerTodos();

  Future<List<MetodoPago>> obtenerActivos();

  Future<MetodoPago> guardar(MetodoPago metodoPago);

  Future<void> eliminar(String id);
}
