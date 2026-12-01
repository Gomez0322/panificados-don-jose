import 'package:don_jose/domain/entities.dart';
import 'package:don_jose/domain/repositories.dart';
import 'package:don_jose/data/seed/seed_data.dart';

class InMemoryCategoriaRepository implements CategoriaRepository {
  final List<Categoria> _categories = List.of(catalogCategories);

  @override
  Future<Categoria?> obtenerPorId(String id) async {
    for (final category in _categories) {
      if (category.id == id) return category;
    }
    return null;
  }

  @override
  Future<List<Categoria>> obtenerTodas() async =>
      List.unmodifiable(_categories);

  @override
  Future<Categoria> guardar(Categoria categoria) async {
    _categories.removeWhere((current) => current.id == categoria.id);
    _categories.add(categoria);
    return categoria;
  }

  @override
  Future<void> eliminar(String id) async =>
      _categories.removeWhere((category) => category.id == id);
}
