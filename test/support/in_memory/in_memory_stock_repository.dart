import 'package:don_jose/domain/entities.dart';
import 'package:don_jose/domain/repositories.dart';
import 'package:don_jose/data/seed/seed_data.dart';

class InMemoryStockRepository implements StockRepository {
  final List<Stock> _stock = List.of(catalogStock);

  @override
  Future<Stock?> obtenerPorId(String id) async {
    for (final stock in _stock) {
      if (stock.id == id) return stock;
    }
    return null;
  }

  @override
  Future<Stock?> obtenerPorProducto(String productoId) async {
    for (final stock in _stock) {
      if (stock.productoId == productoId) return stock;
    }
    return null;
  }

  @override
  Future<List<Stock>> obtenerTodos() async => List.unmodifiable(_stock);

  @override
  Future<Stock> guardar(Stock stock) async {
    _stock.removeWhere((current) => current.id == stock.id);
    _stock.add(stock);
    return stock;
  }

  @override
  Future<void> eliminar(String id) async =>
      _stock.removeWhere((stock) => stock.id == id);
}
