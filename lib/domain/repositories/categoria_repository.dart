import '../entities.dart';

abstract interface class CategoriaRepository {
  Future<Categoria?> obtenerPorId(String id);

  Future<List<Categoria>> obtenerTodas();

  Future<Categoria> guardar(Categoria categoria);

  Future<void> eliminar(String id);
}
