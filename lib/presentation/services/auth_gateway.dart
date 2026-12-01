class AuthIdentity {
  const AuthIdentity({
    required this.uid,
    required this.email,
    required this.emailVerified,
    this.displayName,
  });

  final String uid;
  final String? email;
  final bool emailVerified;
  final String? displayName;
}

class AuthGatewayException implements Exception {
  const AuthGatewayException(this.code);

  final String code;
}

abstract interface class AuthGateway {
  AuthIdentity? get currentUser;

  Future<AuthIdentity> iniciarSesion({
    required String email,
    required String password,
  });

  Future<AuthIdentity> crearCuenta({
    required String email,
    required String password,
  });

  Future<void> actualizarNombre(String nombre);

  Future<void> enviarVerificacionEmail();

  Future<void> solicitarRestablecimientoContrasena(String email);

  Future<void> recargarUsuario();

  Future<void> finalizarPerfil();

  Future<void> cerrarSesion();
}
