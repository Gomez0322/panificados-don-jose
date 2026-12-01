import 'package:flutter/foundation.dart' show debugPrint, kDebugMode;
import 'package:firebase_core/firebase_core.dart' show FirebaseException;

import '../../domain/entities.dart';
import '../../domain/repositories.dart';
import 'auth_gateway.dart';

enum AuthOperationResult {
  authenticated,
  unauthenticated,
  emailVerificationRequired,
  invalidCredentials,
  invalidEmail,
  emailAlreadyExists,
  weakPassword,
  accountInactive,
  identityConflict,
  networkError,
  tooManyRequests,
  configurationError,
  serviceUnavailable,
}

bool esEmailGmailValido(String email) {
  final normalizedEmail = email.trim().toLowerCase();
  final localPart = normalizedEmail.split('@').first;
  return localPart.isNotEmpty &&
      normalizedEmail.endsWith('@gmail.com') &&
      normalizedEmail.lastIndexOf('@') == localPart.length;
}

class AuthService {
  AuthService(
    this._usuarioRepository,
    this._clienteRepository,
    this._authGateway, {
    this.requireEmailVerification = false,
  });

  final UsuarioRepository _usuarioRepository;
  final ClienteRepository _clienteRepository;
  final AuthGateway _authGateway;
  final bool requireEmailVerification;
  Cliente? _currentClient;
  Usuario? _currentUser;

  Cliente? get currentClient => _currentClient;

  Usuario? get currentUser => _currentUser;

  bool get isAuthenticated {
    final identity = _authGateway.currentUser;
    return identity != null &&
        (!requireEmailVerification || identity.emailVerified) &&
        (_currentClient != null || _currentUser != null);
  }

  /// uid de Firebase Auth de la sesión activa; clave del carrito remoto.
  String? get currentUid =>
      isAuthenticated ? _authGateway.currentUser?.uid : null;

  bool get isAdministrator => _currentUser?.rol == RolUsuario.administrador;

  Future<AuthOperationResult> iniciarSesion({
    required String email,
    required String password,
  }) async {
    final normalizedEmail = email.trim().toLowerCase();
    if (!esEmailGmailValido(normalizedEmail)) {
      return AuthOperationResult.invalidEmail;
    }
    await _resetSession();

    try {
      await _authGateway.iniciarSesion(
        email: normalizedEmail,
        password: password,
      );
      await _authGateway.recargarUsuario();
      final identity = _authGateway.currentUser;
      if (identity == null) {
        await cerrarSesion();
        return AuthOperationResult.invalidCredentials;
      }
      if (requireEmailVerification && !identity.emailVerified) {
        await _sendVerificationAndCloseSession();
        return AuthOperationResult.emailVerificationRequired;
      }

      final result = await _activateIdentity(identity);
      if (result != AuthOperationResult.authenticated) {
        await cerrarSesion();
      }
      return result;
    } on AuthGatewayException catch (error) {
      await cerrarSesion();
      return _resultForAuthError(error.code);
    }
  }

  Future<AuthOperationResult> registrar({
    required String nombre,
    required String email,
    required String password,
  }) async {
    final normalizedEmail = email.trim().toLowerCase();
    if (!esEmailGmailValido(normalizedEmail)) {
      return AuthOperationResult.invalidEmail;
    }
    await _resetSession();

    try {
      await _authGateway.crearCuenta(
        email: normalizedEmail,
        password: password,
      );
      await _authGateway.actualizarNombre(nombre.trim());
      return await _activateCreatedIdentity();
    } on AuthGatewayException catch (error) {
      await cerrarSesion();
      return _resultForAuthError(error.code);
    }
  }

  Future<AuthOperationResult> migrarCuentaExistente({
    required String email,
    required String nuevaPassword,
  }) async {
    final normalizedEmail = email.trim().toLowerCase();
    if (!esEmailGmailValido(normalizedEmail)) {
      return AuthOperationResult.invalidEmail;
    }
    await _resetSession();

    try {
      await _authGateway.crearCuenta(
        email: normalizedEmail,
        password: nuevaPassword,
      );
      return await _activateCreatedIdentity();
    } on AuthGatewayException catch (error) {
      await cerrarSesion();
      return _resultForAuthError(error.code);
    }
  }

  Future<AuthOperationResult> restaurarSesion() async {
    if (_authGateway.currentUser == null) {
      return AuthOperationResult.unauthenticated;
    }

    try {
      await _authGateway.recargarUsuario();
      final identity = _authGateway.currentUser;
      if (identity == null ||
          (requireEmailVerification && !identity.emailVerified)) {
        await cerrarSesion();
        return AuthOperationResult.unauthenticated;
      }

      final result = await _activateIdentity(identity);
      if (result != AuthOperationResult.authenticated) {
        await cerrarSesion();
      }
      return result;
    } on AuthGatewayException catch (error) {
      await cerrarSesion();
      return _resultForAuthError(error.code);
    }
  }

  Future<void> solicitarRestablecimientoContrasena({
    required String email,
  }) async {
    final normalizedEmail = email.trim().toLowerCase();
    if (!esEmailGmailValido(normalizedEmail)) {
      throw const AuthGatewayException('invalid-email');
    }

    try {
      await _authGateway.solicitarRestablecimientoContrasena(normalizedEmail);
    } on AuthGatewayException catch (error) {
      if (error.code != 'user-not-found') rethrow;
    }
  }

  Future<void> cerrarSesion() async {
    _currentClient = null;
    _currentUser = null;
    await _authGateway.cerrarSesion();
  }

  Future<void> _resetSession() async {
    _currentClient = null;
    _currentUser = null;
    await _authGateway.cerrarSesion();
  }

  Future<void> _sendVerificationAndCloseSession() async {
    try {
      await _authGateway.enviarVerificacionEmail();
    } finally {
      await cerrarSesion();
    }
  }

  Future<AuthOperationResult> _activateCreatedIdentity() async {
    final identity = _authGateway.currentUser;
    if (identity == null) {
      await cerrarSesion();
      return AuthOperationResult.invalidCredentials;
    }
    if (requireEmailVerification) {
      await _sendVerificationAndCloseSession();
      return AuthOperationResult.emailVerificationRequired;
    }

    final result = await _activateIdentity(identity);
    if (result != AuthOperationResult.authenticated) {
      await cerrarSesion();
    }
    return result;
  }

  Future<AuthOperationResult> _activateIdentity(AuthIdentity identity) async {
    if (identity.email == null || identity.email!.isEmpty) {
      return AuthOperationResult.invalidEmail;
    }
    if (requireEmailVerification && !identity.emailVerified) {
      return AuthOperationResult.emailVerificationRequired;
    }

    await _authGateway.finalizarPerfil();
    try {
      _currentUser = await _usuarioRepository.obtenerPorAuthUid(identity.uid);
    } on FirebaseException catch (error) {
      _logProfileLookupError('usuarios', identity.uid, error);
      rethrow;
    }
    try {
      _currentClient = await _clienteRepository.obtenerPorAuthUid(identity.uid);
    } on FirebaseException catch (error) {
      _logProfileLookupError('clientes', identity.uid, error);
      rethrow;
    }
    if (_currentUser == null && _currentClient == null) {
      if (kDebugMode) {
        debugPrint(
          'AuthService: no Firestore profile found for uid=${identity.uid}; '
          'check usuarios.authUid or clientes.authUid. Admin access also '
          'requires admin_allowlist/${identity.uid}.',
        );
      }
      return AuthOperationResult.identityConflict;
    }
    if (_currentUser?.activo == false || _currentClient?.activo == false) {
      return AuthOperationResult.accountInactive;
    }
    return AuthOperationResult.authenticated;
  }

  void _logProfileLookupError(
    String collection,
    String uid,
    FirebaseException error,
  ) {
    if (kDebugMode) {
      debugPrint(
        'AuthService: Firestore lookup failed in $collection by authUid '
        'for uid=$uid; code=${error.code}, message=${error.message}',
      );
    }
  }

  AuthOperationResult _resultForAuthError(String code) {
    if (kDebugMode) {
      debugPrint('AuthService authentication error code=$code');
    }

    return switch (code) {
      'invalid-email' => AuthOperationResult.invalidEmail,
      'email-already-in-use' => AuthOperationResult.emailAlreadyExists,
      'weak-password' => AuthOperationResult.weakPassword,
      'user-disabled' => AuthOperationResult.accountInactive,
      'user-not-found' ||
      'wrong-password' ||
      'invalid-credential' ||
      'unauthenticated' => AuthOperationResult.invalidCredentials,
      'permission-denied' ||
      'failed-precondition' ||
      'already-exists' => AuthOperationResult.identityConflict,
      'network-request-failed' => AuthOperationResult.networkError,
      'too-many-requests' => AuthOperationResult.tooManyRequests,
      'unauthorized-domain' ||
      'api-key-http-referrer-blocked' ||
      'app-not-authorized' ||
      'invalid-api-key' ||
      'operation-not-allowed' ||
      'web-storage-unsupported' ||
      'operation-not-supported-in-this-environment' =>
        AuthOperationResult.configurationError,
      'unavailable' || 'not-found' => AuthOperationResult.serviceUnavailable,
      _ => throw AuthGatewayException(code),
    };
  }
}
