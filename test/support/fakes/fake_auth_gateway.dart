import 'package:don_jose/domain/entities.dart';
import 'package:don_jose/domain/repositories.dart';
import 'package:don_jose/presentation/services/auth_gateway.dart';

class FakeAuthGateway implements AuthGateway {
  FakeAuthGateway({this.allowUnverifiedFinalization = true});

  final bool allowUnverifiedFinalization;
  final Map<String, _FakeAuthAccount> _accounts = {};
  AuthIdentity? _currentUser;
  final List<String> requestedPasswordResetEmails = [];
  final List<String> verificationEmailRequests = [];
  Future<void> Function(AuthIdentity identity)? finalizeProfileCallback;
  AuthGatewayException? signInError;
  AuthGatewayException? reloadError;
  AuthGatewayException? finalizeProfileError;

  @override
  AuthIdentity? get currentUser => _currentUser;

  void agregarCuenta({
    required String email,
    required String password,
    String? displayName,
    bool emailVerified = false,
  }) {
    _accounts[email.trim().toLowerCase()] = _FakeAuthAccount(
      password: password,
      displayName: displayName,
      emailVerified: emailVerified,
    );
  }

  void verificarCorreo(String email) {
    final normalizedEmail = email.trim().toLowerCase();
    final account = _accounts[normalizedEmail];
    if (account == null) throw StateError('No existe una cuenta de prueba.');
    account.emailVerified = true;
    if (_currentUser?.email == normalizedEmail) {
      _currentUser = _identity(normalizedEmail, account);
    }
  }

  @override
  Future<AuthIdentity> iniciarSesion({
    required String email,
    required String password,
  }) async {
    if (signInError case final error?) throw error;
    final normalizedEmail = email.trim().toLowerCase();
    final account = _accounts[normalizedEmail];
    if (account == null) throw const AuthGatewayException('user-not-found');
    if (account.password != password) {
      throw const AuthGatewayException('wrong-password');
    }
    _currentUser = _identity(normalizedEmail, account);
    return _currentUser!;
  }

  @override
  Future<AuthIdentity> crearCuenta({
    required String email,
    required String password,
  }) async {
    final normalizedEmail = email.trim().toLowerCase();
    if (_accounts.containsKey(normalizedEmail)) {
      throw const AuthGatewayException('email-already-in-use');
    }
    final account = _FakeAuthAccount(
      password: password,
      displayName: null,
      emailVerified: false,
    );
    _accounts[normalizedEmail] = account;
    _currentUser = _identity(normalizedEmail, account);
    return _currentUser!;
  }

  @override
  Future<void> actualizarNombre(String nombre) async {
    final email = _currentUser?.email;
    if (email == null) throw StateError('No hay una cuenta de prueba activa.');
    final account = _accounts[email]!;
    account.displayName = nombre;
    _currentUser = _identity(email, account);
  }

  @override
  Future<void> enviarVerificacionEmail() async {
    final email = _currentUser?.email;
    if (email == null) {
      throw StateError('No hay una cuenta de prueba activa.');
    }
    verificationEmailRequests.add(email);
  }

  @override
  Future<void> solicitarRestablecimientoContrasena(String email) async {
    final normalizedEmail = email.trim().toLowerCase();
    if (!_accounts.containsKey(normalizedEmail)) {
      throw const AuthGatewayException('user-not-found');
    }
    requestedPasswordResetEmails.add(normalizedEmail);
  }

  @override
  Future<void> recargarUsuario() async {
    if (reloadError case final error?) throw error;
    final email = _currentUser?.email;
    if (email != null) {
      _currentUser = _identity(email, _accounts[email]!);
    }
  }

  @override
  Future<void> finalizarPerfil() async {
    if (finalizeProfileError case final error?) throw error;
    final identity = _currentUser;
    if (identity == null ||
        (!allowUnverifiedFinalization && !identity.emailVerified)) {
      throw const AuthGatewayException('permission-denied');
    }
    await finalizeProfileCallback?.call(identity);
  }

  @override
  Future<void> cerrarSesion() async {
    _currentUser = null;
  }

  AuthIdentity _identity(String email, _FakeAuthAccount account) {
    return AuthIdentity(
      uid: 'uid-${email.hashCode}',
      email: email,
      emailVerified: account.emailVerified,
      displayName: account.displayName,
    );
  }
}

FakeAuthGateway fakeAuthGatewayFor({
  required UsuarioRepository users,
  required ClienteRepository clients,
  bool includeAdmin = false,
  bool allowUnverifiedFinalization = true,
}) {
  final gateway = FakeAuthGateway(
    allowUnverifiedFinalization: allowUnverifiedFinalization,
  );
  gateway.finalizeProfileCallback = (identity) async {
    final email = identity.email!;
    final existingUser = await users.obtenerPorEmail(email);
    final existingClient = await clients.obtenerPorEmail(email);
    if ((existingUser?.authUid != null &&
            existingUser!.authUid != identity.uid) ||
        (existingClient?.authUid != null &&
            existingClient!.authUid != identity.uid)) {
      throw const AuthGatewayException('already-exists');
    }

    final name =
        existingUser?.nombre ?? existingClient?.nombre ?? identity.displayName;
    if (name == null || name.trim().isEmpty) {
      throw const AuthGatewayException('failed-precondition');
    }
    final role = existingUser?.rol ?? RolUsuario.vendedor;
    if (existingUser == null || existingUser.authUid != identity.uid) {
      await users.guardar(
        Usuario(
          id: existingUser?.id ?? 'usuario-${identity.uid}',
          nombre: name,
          email: email,
          authUid: identity.uid,
          rol: role,
          activo: existingUser?.activo ?? true,
        ),
      );
    }
    if (existingClient == null && role != RolUsuario.administrador) {
      await clients.guardar(
        Cliente(
          id: 'cliente-${identity.uid}',
          nombre: name,
          email: email,
          authUid: identity.uid,
        ),
      );
    } else if (existingClient != null &&
        existingClient.authUid != identity.uid) {
      await clients.guardar(
        Cliente(
          id: existingClient.id,
          nombre: existingClient.nombre,
          apellido: existingClient.apellido,
          email: existingClient.email,
          authUid: identity.uid,
          telefono: existingClient.telefono,
          documento: existingClient.documento,
          activo: existingClient.activo,
        ),
      );
    }
  };
  if (includeAdmin) {
    gateway.agregarCuenta(
      email: 'admin@gmail.com',
      password: 'test-admin-password',
      displayName: 'Administrador Don José',
      emailVerified: true,
    );
  }
  return gateway;
}

class _FakeAuthAccount {
  _FakeAuthAccount({
    required this.password,
    required this.displayName,
    required this.emailVerified,
  });

  final String password;
  String? displayName;
  bool emailVerified;
}
