import 'package:don_jose/domain/entities.dart';
import 'package:don_jose/domain/repositories.dart';

class InMemoryDireccionRepository implements DireccionRepository {
  final List<Direccion> _addresses = [];

  @override
  Future<Direccion?> obtenerPorId(String id) async {
    for (final address in _addresses) {
      if (address.id == id) return address;
    }
    return null;
  }

  @override
  Future<List<Direccion>> obtenerPorCliente(String clienteId) async =>
      _addresses.where((address) => address.clienteId == clienteId).toList();

  @override
  Future<Direccion?> obtenerPrincipalPorCliente(String clienteId) async {
    for (final address in _addresses) {
      if (address.clienteId == clienteId && address.principal) return address;
    }
    return null;
  }

  @override
  Future<Direccion> guardar(Direccion direccion) async {
    _addresses.removeWhere((address) => address.id == direccion.id);
    _addresses.add(direccion);
    return direccion;
  }

  @override
  Future<void> eliminar(String id) async =>
      _addresses.removeWhere((address) => address.id == id);
}
