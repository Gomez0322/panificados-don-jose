import '../entities.dart';

abstract interface class StockRepository {
  Future<Stock?> obtenerPorId(String id);

  Future<Stock?> obtenerPorProducto(String productoId);

  Future<List<Stock>> obtenerTodos();

  Future<Stock> guardar(Stock stock);

  Future<void> eliminar(String id);
}
