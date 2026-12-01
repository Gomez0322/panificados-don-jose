import 'package:don_jose/domain/entities.dart';
import 'package:don_jose/domain/repositories.dart';

class InMemoryFacturaRepository implements FacturaRepository {
  final List<Factura> _invoices = [];

  @override
  Future<Factura?> obtenerPorId(String id) async {
    for (final invoice in _invoices) {
      if (invoice.id == id) return invoice;
    }
    return null;
  }

  @override
  Future<List<Factura>> obtenerPorCliente(String clienteId) async =>
      _invoices.where((invoice) => invoice.clienteId == clienteId).toList();

  @override
  Future<List<Factura>> obtenerPorEstado(EstadoFactura estado) async =>
      _invoices.where((invoice) => invoice.estado == estado).toList();

  @override
  Future<Factura> guardar(Factura factura) async {
    _invoices.removeWhere((invoice) => invoice.id == factura.id);
    _invoices.add(factura);
    return factura;
  }

  @override
  Future<void> eliminar(String id) async =>
      _invoices.removeWhere((invoice) => invoice.id == id);
}
