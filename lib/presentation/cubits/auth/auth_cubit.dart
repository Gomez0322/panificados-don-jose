import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart' show debugPrint, kDebugMode;
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../services/auth_gateway.dart';
import '../../services/auth_service.dart';
import 'auth_state.dart';

class AuthCubit extends Cubit<AuthState> {
  AuthCubit(this._authService) : super(const AuthState()) {
    unawaited(_restoreSession());
  }

  final AuthService _authService;

  Future<void> login({required String email, required String password}) async {
    emit(const AuthState(status: AuthStatus.loading));
    try {
      final result = await _authService.iniciarSesion(
        email: email,
        password: password,
      );
      _emitResult(result);
    } on FirebaseException catch (error) {
      _logFirebaseException('login', error);
      emit(
        const AuthState(
          status: AuthStatus.failure,
          errorMessage: 'No pudimos cargar los datos de tu cuenta.',
        ),
      );
    } on AuthGatewayException catch (error) {
      _logAuthGatewayException('login', error);
      emit(
        AuthState(
          status: AuthStatus.failure,
          errorMessage: _withDebugCode(
            'No pudimos completar el inicio de sesión.',
            error.code,
          ),
        ),
      );
    }
  }

  Future<void> register({
    required String nombre,
    required String email,
    required String password,
  }) async {
    emit(const AuthState(status: AuthStatus.loading));
    try {
      final result = await _authService.registrar(
        nombre: nombre,
        email: email,
        password: password,
      );
      _emitResult(result);
    } on FirebaseException catch (error) {
      _logFirebaseException('register', error);
      emit(
        const AuthState(
          status: AuthStatus.failure,
          errorMessage: 'No pudimos guardar los datos de tu cuenta.',
        ),
      );
    } on AuthGatewayException catch (error) {
      _logAuthGatewayException('register', error);
      emit(
        AuthState(
          status: AuthStatus.failure,
          errorMessage: _withDebugCode(
            'No pudimos crear tu cuenta.',
            error.code,
          ),
        ),
      );
    }
  }

  Future<void> migrateExistingAccount({
    required String email,
    required String newPassword,
  }) async {
    emit(const AuthState(status: AuthStatus.loading));
    try {
      final result = await _authService.migrarCuentaExistente(
        email: email,
        nuevaPassword: newPassword,
      );
      _emitResult(result);
    } on FirebaseException catch (error) {
      _logFirebaseException('migrateExistingAccount', error);
      emit(
        const AuthState(
          status: AuthStatus.failure,
          errorMessage: 'No pudimos consultar los datos de la cuenta anterior.',
        ),
      );
    } on AuthGatewayException catch (error) {
      _logAuthGatewayException('migrateExistingAccount', error);
      emit(
        AuthState(
          status: AuthStatus.failure,
          errorMessage: _withDebugCode(
            'No pudimos iniciar la migración de la cuenta.',
            error.code,
          ),
        ),
      );
    }
  }

  Future<void> logout() async {
    await _authService.cerrarSesion();
    emit(const AuthState());
  }

  Future<void> requestPasswordReset({required String email}) async {
    emit(const AuthState(status: AuthStatus.loading));
    try {
      await _authService.solicitarRestablecimientoContrasena(email: email);
      emit(
        const AuthState(
          status: AuthStatus.passwordResetSent,
          errorMessage: 'Si existe una cuenta con ese correo, recibirás instrucciones para restablecer la contraseña.',
        ),
      );
    } on AuthGatewayException catch (error) {
      final message = switch (error.code) {
        'invalid-email' => 'Ingresá un correo válido terminado en @gmail.com.',
        'too-many-requests' =>
          'Hubo demasiados intentos. Esperá un momento y volvé a probar.',
        _ => 'No pudimos procesar la solicitud. Intentá nuevamente más tarde.',
      };
      emit(AuthState(status: AuthStatus.failure, errorMessage: message));
    }
  }

  Future<void> _restoreSession() async {
    try {
      final result = await _authService.restaurarSesion();
      if (result == AuthOperationResult.authenticated) {
        emit(
          AuthState(
            status: AuthStatus.authenticated,
            user: _authService.currentUser,
          ),
        );
      } else if (result != AuthOperationResult.unauthenticated) {
        _emitResult(result);
      }
    } on FirebaseException catch (error) {
      _logFirebaseException('restoreSession', error);
      emit(
        const AuthState(
          status: AuthStatus.failure,
          errorMessage: 'No pudimos restaurar la sesión.',
        ),
      );
    } on AuthGatewayException catch (error) {
      _logAuthGatewayException('restoreSession', error);
      emit(
        AuthState(
          status: AuthStatus.failure,
          errorMessage: _withDebugCode(
            'No pudimos restaurar la sesión.',
            error.code,
          ),
        ),
      );
    }
  }

  void _emitResult(AuthOperationResult result) {
    switch (result) {
      case AuthOperationResult.authenticated:
        emit(
          AuthState(
            status: AuthStatus.authenticated,
            user: _authService.currentUser,
          ),
        );
      case AuthOperationResult.emailVerificationRequired:
        emit(
          const AuthState(
            status: AuthStatus.emailVerificationRequired,
            errorMessage: 'Te enviamos un correo. Verificá tu dirección y luego iniciá sesión.',
          ),
        );
      case AuthOperationResult.unauthenticated:
        _emitFailure('Iniciá sesión para continuar.');
      case AuthOperationResult.invalidCredentials:
        _emitFailure(
          'Email o contraseña incorrectos. Si tu cuenta es anterior, usá la opción Migrar cuenta.',
        );
      case AuthOperationResult.invalidEmail:
        _emitFailure('Ingresá un correo válido terminado en @gmail.com.');
      case AuthOperationResult.emailAlreadyExists:
        _emitFailure(
          'Ya existe una cuenta de Firebase con ese correo. Iniciá sesión o contactá al negocio para recuperar el acceso.',
        );
      case AuthOperationResult.weakPassword:
        _emitFailure('La contraseña debe tener al menos 6 caracteres.');
      case AuthOperationResult.accountInactive:
        _emitFailure('La cuenta está inactiva. Contactá al negocio.');
      case AuthOperationResult.identityConflict:
        _emitFailure(
          'No encontramos un perfil vinculado. Revisá usuarios/{id}.authUid '
          'o clientes/{id}.authUid; para administrador, admin_allowlist/{uid}.',
        );
      case AuthOperationResult.networkError:
        _emitFailure('No se pudo conectar con Firebase. Revisá tu conexión.');
      case AuthOperationResult.tooManyRequests:
        _emitFailure(
          'Hubo demasiados intentos. Esperá un momento y volvé a probar.',
        );
      case AuthOperationResult.configurationError:
        _emitFailure(
          'La autenticación de Firebase no está configurada para este dominio o proveedor.',
        );
      case AuthOperationResult.serviceUnavailable:
        _emitFailure(
          'El servicio de autenticación no está disponible. Intentá nuevamente más tarde.',
        );
    }
  }

  void _emitFailure(String message) {
    emit(AuthState(status: AuthStatus.failure, errorMessage: message));
  }

  void _logAuthGatewayException(String operation, AuthGatewayException error) {
    if (kDebugMode) {
      debugPrint(
        'AuthCubit.$operation failed: AuthGatewayException code=${error.code}',
      );
    }
  }

  void _logFirebaseException(String operation, FirebaseException error) {
    if (kDebugMode) {
      debugPrint(
        'AuthCubit.$operation failed: FirebaseException '
        'plugin=${error.plugin} code=${error.code} message=${error.message}',
      );
    }
  }

  static String _withDebugCode(String message, String code) =>
      kDebugMode ? '$message (Firebase code: $code)' : message;
}
