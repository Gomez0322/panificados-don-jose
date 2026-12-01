import '../entities.dart';

abstract interface class ProductoRepository {
  Future<Producto?> obtenerPorId(String id);

  Future<List<Producto>> obtenerTodos();

  Future<List<Producto>> obtenerPorCategoria(String categoriaId);

  Future<Producto> guardar(Producto producto);

  Future<void> eliminar(String id);
}
