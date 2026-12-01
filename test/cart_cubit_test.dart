import 'package:don_jose/data/seed/seed_data.dart';
import 'package:don_jose/domain/entities.dart';
import 'package:don_jose/presentation/cubits/cart/cart_cubit.dart';
import 'package:don_jose/presentation/cubits/cart/cart_state.dart';
import 'package:don_jose/presentation/services/cart_service.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/in_memory/in_memory_cart_repository.dart';
import 'support/in_memory/in_memory_producto_repository.dart';

void main() {
  late InMemoryCartRepository repository;
  late CartCubit cubit;
  final product = catalogProducts.first;

  setUp(() {
    repository = InMemoryCartRepository();
    cubit = CartCubit(
      CartService(),
      repository: repository,
      productos: InMemoryProductoRepository(),
    );
  });

  tearDown(() => cubit.close());

  test('al iniciar sesión recupera el carrito guardado', () async {
    await repository.save('u1', [CartItem(productId: product.id, quantity: 2)]);
    await cubit.bindUser('u1');
    await pumpEventQueue();
    expect(cubit.state.itemCount, 2);
    expect(cubit.state.lines.single.product.id, product.id);
  });

  test('cada cambio local se persiste en el repositorio', () async {
    await cubit.bindUser('u1');
    await pumpEventQueue();
    final line = CartLineState(product: product, quantity: 1);
    cubit.add(line);
    cubit.add(line, quantity: 2);
    expect(repository.itemsFor('u1').single.quantity, 3);
    cubit.updateQuantity(line, 1);
    expect(repository.itemsFor('u1').single.quantity, 1);
    cubit.remove(product.id);
    expect(repository.itemsFor('u1'), isEmpty);
  });

  test(
    'el carrito de invitado se fusiona con el guardado al iniciar sesión',
    () async {
      cubit.add(CartLineState(product: product, quantity: 1));
      await repository.save('u1', [
        CartItem(productId: product.id, quantity: 2),
      ]);
      await cubit.bindUser('u1');
      await pumpEventQueue();
      expect(cubit.state.itemCount, 3);
      expect(repository.itemsFor('u1').single.quantity, 3);
    },
  );

  test('cuando el servidor vacía el carrito (pago aprobado) la UI se vacía en tiempo real', () async {
    await repository.save('u1', [CartItem(productId: product.id, quantity: 2)]);
    await cubit.bindUser('u1');
    await pumpEventQueue();
    expect(cubit.state.itemCount, 2);

    repository.serverSet('u1', const []);
    await pumpEventQueue();
    expect(cubit.state.itemCount, 0);
  });

  test(
    'al cerrar sesión se limpia el carrito local pero no el remoto',
    () async {
      await repository.save('u1', [
        CartItem(productId: product.id, quantity: 2),
      ]);
      await cubit.bindUser('u1');
      await pumpEventQueue();
      await cubit.bindUser(null);
      expect(cubit.state.itemCount, 0);
      expect(repository.itemsFor('u1').single.quantity, 2);
    },
  );

  test('ignora productos inexistentes del carrito remoto', () async {
    await repository.save('u1', [
      CartItem(productId: 'no-existe', quantity: 5),
      CartItem(productId: product.id, quantity: 1),
    ]);
    await cubit.bindUser('u1');
    await pumpEventQueue();
    expect(cubit.state.itemCount, 1);
  });

  test('sin repositorio funciona solo en memoria', () {
    final local = CartCubit(CartService());
    local.add(CartLineState(product: product, quantity: 1));
    expect(local.state.itemCount, 1);
    local.close();
  });
}
