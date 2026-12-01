import 'package:flutter_test/flutter_test.dart';

import 'package:don_jose/domain/entities.dart';
import 'package:don_jose/presentation/services/auth_gateway.dart';
import 'package:don_jose/presentation/services/auth_service.dart';

import 'support/fakes/fake_auth_gateway.dart';
import 'support/in_memory/in_memory_cliente_repository.dart';
import 'support/in_memory/in_memory_usuario_repository.dart';

void main() {
  test(
    'puede exigir verificación y activa el perfil después de confirmarlo',
    () async {
      final users = InMemoryUsuarioRepository();
      final clients = InMemoryClienteRepository();
      final gateway = fakeAuthGatewayFor(users: users, clients: clients);
      final authService = AuthService(
        users,
        clients,
        gateway,
        requireEmailVerification: true,
      );

      expect(
        await authService.registrar(
          nombre: 'Ana',
          email: 'ana@gmail.com',
          password: 'secreto123',
        ),
        AuthOperationResult.emailVerificationRequired,
      );
      expect(authService.isAuthenticated, isFalse);

      expect(
        await authService.iniciarSesion(
          email: 'ana@gmail.com',
          password: 'secreto123',
        ),
        AuthOperationResult.emailVerificationRequired,
      );
      expect(authService.currentClient, isNull);

      gateway.verificarCorreo('ana@gmail.com');
      expect(
        await authService.iniciarSesion(
          email: 'ana@gmail.com',
          password: 'secreto123',
        ),
        AuthOperationResult.authenticated,
      );
      expect(authService.currentClient?.nombre, 'Ana');
      expect(authService.currentUser?.authUid, isNotNull);
      expect(
        await authService.iniciarSesion(
          email: 'ana@gmail.com',
          password: 'incorrecta',
        ),
        AuthOperationResult.invalidCredentials,
      );
    },
  );

  test(
    'migra una cuenta anterior sin cambiar sus identificadores ni su rol',
    () async {
      final users = InMemoryUsuarioRepository();
      final clients = InMemoryClienteRepository();
      final gateway = fakeAuthGatewayFor(users: users, clients: clients);
      final authService = AuthService(
        users,
        clients,
        gateway,
        requireEmailVerification: true,
      );
      await users.guardar(
        const Usuario(
          id: 'legacy-user-1',
          nombre: 'Ana',
          email: 'ana@gmail.com',
          rol: RolUsuario.vendedor,
        ),
      );
      await clients.guardar(
        const Cliente(
          id: 'legacy-client-1',
          nombre: 'Ana',
          email: 'ana@gmail.com',
        ),
      );
      expect(
        await authService.iniciarSesion(
          email: 'ana@gmail.com',
          password: 'legacy-password-not-used',
        ),
        AuthOperationResult.invalidCredentials,
      );

      expect(
        await authService.migrarCuentaExistente(
          email: 'ana@gmail.com',
          nuevaPassword: 'nueva-clave-segura',
        ),
        AuthOperationResult.emailVerificationRequired,
      );
      expect(authService.isAuthenticated, isFalse);
      gateway.verificarCorreo('ana@gmail.com');

      expect(
        await authService.iniciarSesion(
          email: 'ana@gmail.com',
          password: 'nueva-clave-segura',
        ),
        AuthOperationResult.authenticated,
      );
      expect(authService.currentUser?.id, 'legacy-user-1');
      expect(authService.currentClient?.id, 'legacy-client-1');
      expect(authService.currentUser?.authUid, isNotNull);
      expect(authService.currentClient?.authUid, isNotNull);
    },
  );

  test(
    'conserva el acceso administrativo al migrar una cuenta verificada',
    () async {
      final users = InMemoryUsuarioRepository();
      final clients = InMemoryClienteRepository();
      final gateway = fakeAuthGatewayFor(
        users: users,
        clients: clients,
        includeAdmin: true,
      );
      final authService = AuthService(users, clients, gateway);

      expect(
        await authService.iniciarSesion(
          email: 'admin@gmail.com',
          password: 'test-admin-password',
        ),
        AuthOperationResult.authenticated,
      );
      expect(authService.isAuthenticated, isTrue);
      expect(authService.isAdministrator, isTrue);
    },
  );

  test(
    'por defecto activa registro y login sin verificar ni enviar correo',
    () async {
      final users = InMemoryUsuarioRepository();
      final clients = InMemoryClienteRepository();
      final gateway = fakeAuthGatewayFor(
        users: users,
        clients: clients,
        allowUnverifiedFinalization: true,
      );
      final authService = AuthService(users, clients, gateway);

      expect(
        await authService.registrar(
          nombre: 'Ana',
          email: 'ana@gmail.com',
          password: 'secreto123',
        ),
        AuthOperationResult.authenticated,
      );
      expect(authService.isAuthenticated, isTrue);
      expect(gateway.verificationEmailRequests, isEmpty);

      await authService.cerrarSesion();
      expect(
        await authService.iniciarSesion(
          email: 'ana@gmail.com',
          password: 'secreto123',
        ),
        AuthOperationResult.authenticated,
      );
      expect(
        await authService.restaurarSesion(),
        AuthOperationResult.authenticated,
      );
      expect(gateway.verificationEmailRequests, isEmpty);
    },
  );

  test('por defecto migra perfiles sin enviar verificación', () async {
    final users = InMemoryUsuarioRepository();
    final clients = InMemoryClienteRepository();
    final gateway = fakeAuthGatewayFor(
      users: users,
      clients: clients,
      allowUnverifiedFinalization: true,
    );
    final authService = AuthService(users, clients, gateway);
    await users.guardar(
      const Usuario(
        id: 'legacy-user-1',
        nombre: 'Ana',
        email: 'ana@gmail.com',
        rol: RolUsuario.vendedor,
      ),
    );
    await clients.guardar(
      const Cliente(
        id: 'legacy-client-1',
        nombre: 'Ana',
        email: 'ana@gmail.com',
      ),
    );

    expect(
      await authService.migrarCuentaExistente(
        email: 'ana@gmail.com',
        nuevaPassword: 'nueva-clave-segura',
      ),
      AuthOperationResult.authenticated,
    );
    expect(authService.currentUser?.id, 'legacy-user-1');
    expect(authService.currentClient?.id, 'legacy-client-1');
    expect(gateway.verificationEmailRequests, isEmpty);
  });

  test(
    'traduce errores de Auth y recarga durante el inicio de sesión',
    () async {
      final users = InMemoryUsuarioRepository();
      final clients = InMemoryClienteRepository();
      final gateway = FakeAuthGateway()
        ..signInError = const AuthGatewayException('unauthorized-domain');
      final authService = AuthService(users, clients, gateway);

      expect(
        await authService.iniciarSesion(
          email: 'ana@gmail.com',
          password: 'secreto123',
        ),
        AuthOperationResult.configurationError,
      );

      gateway
        ..signInError = null
        ..agregarCuenta(
          email: 'ana@gmail.com',
          password: 'secreto123',
          displayName: 'Ana',
          emailVerified: true,
        )
        ..reloadError = const AuthGatewayException('network-request-failed');

      expect(
        await authService.iniciarSesion(
          email: 'ana@gmail.com',
          password: 'secreto123',
        ),
        AuthOperationResult.networkError,
      );
      expect(gateway.currentUser, isNull);
    },
  );

  test('traduce errores de activación y restauración de sesión', () async {
    final users = InMemoryUsuarioRepository();
    final clients = InMemoryClienteRepository();
    final gateway = fakeAuthGatewayFor(users: users, clients: clients)
      ..agregarCuenta(
        email: 'ana@gmail.com',
        password: 'secreto123',
        displayName: 'Ana',
        emailVerified: true,
      )
      ..finalizeProfileError = const AuthGatewayException('already-exists');
    final authService = AuthService(users, clients, gateway);

    expect(
      await authService.iniciarSesion(
        email: 'ana@gmail.com',
        password: 'secreto123',
      ),
      AuthOperationResult.identityConflict,
    );
    expect(gateway.currentUser, isNull);

    gateway.finalizeProfileError = null;
    expect(
      await authService.iniciarSesion(
        email: 'ana@gmail.com',
        password: 'secreto123',
      ),
      AuthOperationResult.authenticated,
    );

    gateway.reloadError = const AuthGatewayException('too-many-requests');
    expect(
      await authService.restaurarSesion(),
      AuthOperationResult.tooManyRequests,
    );
    expect(gateway.currentUser, isNull);
  });

  test('rechaza emails no permitidos', () async {
    final authService = AuthService(
      InMemoryUsuarioRepository(),
      InMemoryClienteRepository(),
      fakeAuthGatewayFor(
        users: InMemoryUsuarioRepository(),
        clients: InMemoryClienteRepository(),
      ),
    );

    expect(
      await authService.registrar(
        nombre: 'Ana',
        email: 'ana@hotmail.com',
        password: 'secreto123',
      ),
      AuthOperationResult.invalidEmail,
    );
    expect(
      await authService.iniciarSesion(
        email: 'ana@gmail.com.extra',
        password: 'secreto123',
      ),
      AuthOperationResult.invalidEmail,
    );
  });

  test(
    'solicita restablecimiento sin revelar si el email está registrado',
    () async {
      final users = InMemoryUsuarioRepository();
      final clients = InMemoryClienteRepository();
      final gateway = fakeAuthGatewayFor(users: users, clients: clients);
      final authService = AuthService(users, clients, gateway);

      await authService.solicitarRestablecimientoContrasena(
        email: 'no-existe@gmail.com',
      );
      expect(gateway.requestedPasswordResetEmails, isEmpty);

      gateway.agregarCuenta(
        email: 'ana@gmail.com',
        password: 'secreto123',
        emailVerified: true,
      );
      await authService.solicitarRestablecimientoContrasena(
        email: 'ANA@gmail.com',
      );
      expect(gateway.requestedPasswordResetEmails, ['ana@gmail.com']);
    },
  );

  test('rechaza emails inválidos al solicitar restablecimiento', () async {
    final users = InMemoryUsuarioRepository();
    final clients = InMemoryClienteRepository();
    final authService = AuthService(
      users,
      clients,
      fakeAuthGatewayFor(users: users, clients: clients),
    );

    await expectLater(
      authService.solicitarRestablecimientoContrasena(email: 'ana@example.com'),
      throwsA(
        isA<AuthGatewayException>().having(
          (error) => error.code,
          'code',
          'invalid-email',
        ),
      ),
    );
  });
}
