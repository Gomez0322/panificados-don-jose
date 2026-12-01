import 'package:flutter_test/flutter_test.dart';

import 'support/in_memory/in_memory_cliente_repository.dart';
import 'support/in_memory/in_memory_usuario_repository.dart';

import 'package:don_jose/domain/entities.dart';
import 'package:don_jose/presentation/cubits/auth/auth_cubit.dart';
import 'package:don_jose/presentation/cubits/auth/auth_state.dart';
import 'package:don_jose/presentation/cubits/cart/cart_cubit.dart';
import 'package:don_jose/presentation/cubits/cart/cart_state.dart';
import 'package:don_jose/presentation/services/auth_service.dart';
import 'package:don_jose/presentation/services/cart_service.dart';

import 'support/fakes/fake_auth_gateway.dart';

void main() {
  test('AuthCubit espera verificación de correo antes de autenticar', () async {
    final users = InMemoryUsuarioRepository();
    final clients = InMemoryClienteRepository();
    final gateway = fakeAuthGatewayFor(users: users, clients: clients);
    final authCubit = AuthCubit(
      AuthService(users, clients, gateway, requireEmailVerification: true),
    );
    final states = <AuthState>[];
    final subscription = authCubit.stream.listen(states.add);

    await authCubit.register(
      nombre: 'Ana',
      email: 'ana@gmail.com',
      password: 'secreto123',
    );
    expect(authCubit.state.status, AuthStatus.emailVerificationRequired);
    gateway.verificarCorreo('ana@gmail.com');
    await authCubit.login(email: 'ana@gmail.com', password: 'secreto123');
    await Future<void>.delayed(Duration.zero);

    expect(
      states.map((state) => state.status),
      containsAllInOrder([
        AuthStatus.loading,
        AuthStatus.emailVerificationRequired,
        AuthStatus.loading,
        AuthStatus.authenticated,
      ]),
    );
    expect(authCubit.state.isAuthenticated, isTrue);
    await subscription.cancel();
    await authCubit.close();
  });

  test('CartCubit actualiza cantidad y total', () {
    final cartCubit = CartCubit(CartService());
    const product = Producto(
      id: 'pan',
      nombre: 'Pan',
      precio: 4,
      categoriaId: 'panes',
    );
    const line = CartLineState(product: product, quantity: 1);

    cartCubit.add(line);
    cartCubit.add(line, quantity: 2);

    expect(cartCubit.state.itemCount, 3);
    expect(cartCubit.state.total, 12);

    cartCubit.updateQuantity(line, 1);
    expect(cartCubit.state.itemCount, 1);
    expect(cartCubit.state.total, 4);
    cartCubit.close();
  });
}
