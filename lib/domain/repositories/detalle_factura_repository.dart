import '../entities.dart';

abstract interface class DetalleFacturaRepository {
  Future<DetalleFactura?> obtenerPorId(String id);

  Future<List<DetalleFactura>> obtenerPorFactura(String facturaId);

  Future<List<DetalleFactura>> obtenerPorProducto(String productoId);

  Future<DetalleFactura> guardar(DetalleFactura detalle);

  Future<void> eliminar(String id);
}
