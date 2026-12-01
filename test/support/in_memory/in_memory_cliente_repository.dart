import 'package:don_jose/domain/entities.dart';
import 'package:don_jose/domain/repositories.dart';

class InMemoryClienteRepository implements ClienteRepository {
  final List<Cliente> _clients = [];

  @override
  Future<Cliente?> obtenerPorId(String id) async {
    for (final client in _clients) {
      if (client.id == id) return client;
    }
    return null;
  }

  @override
  Future<Cliente?> obtenerPorEmail(String email) async {
    final normalizedEmail = email.trim().toLowerCase();
    for (final client in _clients) {
      if (client.email.toLowerCase() == normalizedEmail) return client;
    }
    return null;
  }

  @override
  Future<Cliente?> obtenerPorAuthUid(String authUid) async {
    for (final client in _clients) {
      if (client.authUid == authUid) return client;
    }
    return null;
  }

  @override
  Future<List<Cliente>> obtenerTodos() async => List.unmodifiable(_clients);

  @override
  Future<Cliente> guardar(Cliente cliente) async {
    _clients.removeWhere((current) => current.id == cliente.id);
    _clients.add(cliente);
    return cliente;
  }

  @override
  Future<void> eliminar(String id) async =>
      _clients.removeWhere((client) => client.id == id);
}
