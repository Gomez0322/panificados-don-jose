import '../entities.dart';

abstract interface class FacturaRepository {
  Future<Factura?> obtenerPorId(String id);

  Future<List<Factura>> obtenerPorCliente(String clienteId);

  Future<List<Factura>> obtenerPorEstado(EstadoFactura estado);

  Future<Factura> guardar(Factura factura);

  Future<void> eliminar(String id);
}
