import '../entities.dart';

abstract interface class ClienteRepository {
  Future<Cliente?> obtenerPorId(String id);

  Future<Cliente?> obtenerPorEmail(String email);

  Future<Cliente?> obtenerPorAuthUid(String authUid);

  Future<List<Cliente>> obtenerTodos();

  Future<Cliente> guardar(Cliente cliente);

  Future<void> eliminar(String id);
}
