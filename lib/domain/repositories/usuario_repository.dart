import '../entities.dart';

abstract interface class UsuarioRepository {
  Future<Usuario?> obtenerPorId(String id);

  Future<Usuario?> obtenerPorEmail(String email);

  Future<Usuario?> obtenerPorAuthUid(String authUid);

  Future<List<Usuario>> obtenerTodos();

  Future<Usuario> guardar(Usuario usuario);

  Future<void> eliminar(String id);
}
