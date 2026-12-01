import 'package:don_jose/domain/entities.dart';
import 'package:don_jose/domain/repositories.dart';

class InMemoryUsuarioRepository implements UsuarioRepository {
  final List<Usuario> _users = [
    const Usuario(
      id: 'usuario-admin',
      nombre: 'Administrador Don José',
      email: 'admin@gmail.com',
      rol: RolUsuario.administrador,
    ),
  ];

  @override
  Future<Usuario?> obtenerPorId(String id) async {
    for (final user in _users) {
      if (user.id == id) return user;
    }
    return null;
  }

  @override
  Future<Usuario?> obtenerPorEmail(String email) async {
    final normalizedEmail = email.trim().toLowerCase();
    for (final user in _users) {
      if (user.email.toLowerCase() == normalizedEmail) return user;
    }
    return null;
  }

  @override
  Future<Usuario?> obtenerPorAuthUid(String authUid) async {
    for (final user in _users) {
      if (user.authUid == authUid) return user;
    }
    return null;
  }

  @override
  Future<List<Usuario>> obtenerTodos() async => List.unmodifiable(_users);

  @override
  Future<Usuario> guardar(Usuario usuario) async {
    _users.removeWhere((user) => user.id == usuario.id);
    _users.add(usuario);
    return usuario;
  }

  @override
  Future<void> eliminar(String id) async =>
      _users.removeWhere((user) => user.id == id);
}
