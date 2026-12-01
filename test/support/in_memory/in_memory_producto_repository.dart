import 'package:don_jose/domain/entities.dart';
import 'package:don_jose/domain/repositories.dart';
import 'package:don_jose/data/seed/seed_data.dart';

class InMemoryProductoRepository implements ProductoRepository {
  final List<Producto> _products = List.of(catalogProducts);

  @override
  Future<Producto?> obtenerPorId(String id) async {
    for (final product in _products) {
      if (product.id == id) return product;
    }
    return null;
  }

  @override
  Future<List<Producto>> obtenerTodos() async => List.unmodifiable(_products);

  @override
  Future<List<Producto>> obtenerPorCategoria(String categoriaId) async {
    return _products
        .where((product) => product.categoriaId == categoriaId)
        .toList();
  }

  @override
  Future<Producto> guardar(Producto producto) async {
    _products.removeWhere((current) => current.id == producto.id);
    _products.add(producto);
    return producto;
  }

  @override
  Future<void> eliminar(String id) async =>
      _products.removeWhere((product) => product.id == id);
}
