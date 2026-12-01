import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart' show debugPrint, kDebugMode;

import 'auth_gateway.dart';

class FirebaseAuthGateway implements AuthGateway {
  FirebaseAuthGateway(
    this._firebaseAuth,
    this._functions, {
    this.allowUnavailableProfileFinalization = false,
  });

  final FirebaseAuth _firebaseAuth;
  final FirebaseFunctions _functions;
  final bool allowUnavailableProfileFinalization;

  @override
  AuthIdentity? get currentUser => _identidad(_firebaseAuth.currentUser);

  @override
  Future<AuthIdentity> iniciarSesion({
    required String email,
    required String password,
  }) async {
    try {
      final credential = await _firebaseAuth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      return _identidadRequerida(credential.user);
    } on FirebaseAuthException catch (error) {
      throw AuthGatewayException(error.code);
    }
  }

  @override
  Future<AuthIdentity> crearCuenta({
    required String email,
    required String password,
  }) async {
    try {
      final credential = await _firebaseAuth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
      return _identidadRequerida(credential.user);
    } on FirebaseAuthException catch (error) {
      throw AuthGatewayException(error.code);
    }
  }

  @override
  Future<void> actualizarNombre(String nombre) async {
    try {
      await _firebaseAuth.currentUser?.updateDisplayName(nombre);
    } on FirebaseAuthException catch (error) {
      throw AuthGatewayException(error.code);
    }
  }

  @override
  Future<void> enviarVerificacionEmail() async {
    try {
      await _firebaseAuth.currentUser?.sendEmailVerification();
    } on FirebaseAuthException catch (error) {
      throw AuthGatewayException(error.code);
    }
  }

  @override
  Future<void> solicitarRestablecimientoContrasena(String email) async {
    try {
      await _firebaseAuth.sendPasswordResetEmail(email: email);
    } on FirebaseAuthException catch (error) {
      throw AuthGatewayException(error.code);
    }
  }

  @override
  Future<void> recargarUsuario() async {
    try {
      await _firebaseAuth.currentUser?.reload();
    } on FirebaseAuthException catch (error) {
      throw AuthGatewayException(error.code);
    }
  }

  @override
  Future<void> finalizarPerfil() async {
    try {
      await _functions.httpsCallable('finalizeAccountProfile').call();
      await _firebaseAuth.currentUser?.getIdToken(true);
    } on FirebaseFunctionsException catch (error) {
      if (allowUnavailableProfileFinalization &&
          (error.code == 'unavailable' ||
              error.code == 'not-found' ||
              error.code == 'internal')) {
        if (kDebugMode) {
          debugPrint(
            'FirebaseAuthGateway: finalizeAccountProfile failed '
            '(code=${error.code}, message=${error.message}); '
            'continuing with existing Firestore profile if present. '
            'An admin claim still requires successful server-side finalization.',
          );
        }
        return;
      }
      throw AuthGatewayException(error.code);
    } on FirebaseAuthException catch (error) {
      throw AuthGatewayException(error.code);
    }
  }

  @override
  Future<void> cerrarSesion() => _firebaseAuth.signOut();

  AuthIdentity? _identidad(User? user) {
    if (user == null) return null;
    return AuthIdentity(
      uid: user.uid,
      email: user.email,
      emailVerified: user.emailVerified,
      displayName: user.displayName,
    );
  }

  AuthIdentity _identidadRequerida(User? user) {
    final identity = _identidad(user);
    if (identity == null) {
      throw StateError('Firebase Authentication no devolvió un usuario.');
    }
    return identity;
  }
}
