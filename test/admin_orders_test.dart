import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:don_jose/app/di/service_locator.dart';
import 'package:don_jose/domain/entities.dart';
import 'package:don_jose/domain/repositories.dart';
import 'package:don_jose/presentation/pages/admin_orders_page.dart';
import 'package:don_jose/presentation/pages/delivery_tracking_page.dart';
import 'package:don_jose/presentation/pages/my_orders_page.dart';
import 'package:don_jose/presentation/services/auth_gateway.dart';
import 'package:don_jose/presentation/services/auth_service.dart';

import 'support/fakes/fake_auth_gateway.dart';
import 'support/in_memory/in_memory_pedido_repository.dart';
import 'support/in_memory_setup.dart';

void main() {
  testWidgets('Mis pedidos refleja en vivo cambios de estado y stock', (
    WidgetTester tester,
  ) async {
    registrarRepositoriosEnMemoria();
    configureDependencies();
    await getIt<AuthService>().cerrarSesion();
    final email =
        'seguimiento${DateTime.now().microsecondsSinceEpoch}@gmail.com';
    final authService = getIt<AuthService>();
    await authService.registrar(
      nombre: 'Cliente de seguimiento',
      email: email,
      password: 'secreto123',
    );
    (getIt<AuthGateway>() as FakeAuthGateway).verificarCorreo(email);
    await authService.iniciarSesion(email: email, password: 'secreto123');

    final repository = getIt<PedidoRepository>() as InMemoryPedidoRepository;
    await repository.limpiar();
    final client = authService.currentClient!;
    final order = Pedido(
      id: 'pedido-live-${DateTime.now().microsecondsSinceEpoch}',
      clienteId: client.id,
      fecha: DateTime.now(),
      estado: EstadoPedido.pendiente,
      stockReservationActive: true,
      stockStatus: 'reservado',
    );
    await repository.guardar(order);
    await tester.pumpWidget(const MaterialApp(home: MyOrdersPage()));
    await tester.pumpAndSettle();

    expect(find.text('Pendiente de pago'), findsOneWidget);
    expect(find.text('Stock reservado'), findsOneWidget);

    await repository.guardar(
      Pedido(
        id: order.id,
        clienteId: order.clienteId,
        fecha: order.fecha,
        estado: EstadoPedido.preparado,
        stockConsumed: true,
        stockStatus: 'descontado',
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('En preparación'), findsOneWidget);
    expect(find.text('Stock descontado'), findsOneWidget);
  });

  testWidgets(
    'el estado actualizado por administración aparece en Mis pedidos',
    (WidgetTester tester) async {
      registrarRepositoriosEnMemoria();
      configureDependencies();
      await getIt<AuthService>().cerrarSesion();

      final email = 'pedido${DateTime.now().microsecondsSinceEpoch}@gmail.com';
      final authService = getIt<AuthService>();
      await authService.registrar(
        nombre: 'Cliente de prueba',
        email: email,
        password: 'secreto123',
      );
      (getIt<AuthGateway>() as FakeAuthGateway).verificarCorreo(email);
      await authService.iniciarSesion(email: email, password: 'secreto123');
      final client = authService.currentClient!;
      final orderRepository =
          getIt<PedidoRepository>() as InMemoryPedidoRepository;
      await orderRepository.limpiar();
      final order = Pedido(
        id: 'pedido-${DateTime.now().microsecondsSinceEpoch}',
        clienteId: client.id,
        fecha: DateTime.now(),
        total: 25,
      );
      await orderRepository.guardar(order);

      await tester.pumpWidget(const MaterialApp(home: AdminOrdersPage()));
      await tester.pumpAndSettle();

      for (final (label, expectedStatus) in [
        ('Pagado', EstadoPedido.confirmado),
        ('En preparación', EstadoPedido.preparado),
        ('Listo', EstadoPedido.enviado),
        ('Entregado', EstadoPedido.entregado),
      ]) {
        await tester.tap(find.byType(DropdownButtonFormField<EstadoPedido>));
        await tester.pumpAndSettle();
        await tester.tap(find.text(label).last);
        await tester.pumpAndSettle();

        expect(
          find.textContaining('No se pudo actualizar el estado del pedido'),
          findsNothing,
        );
        expect(
          (await getIt<PedidoRepository>().obtenerPorId(order.id))?.estado,
          expectedStatus,
        );
      }

      await tester.pumpWidget(const MaterialApp(home: MyOrdersPage()));
      await tester.pumpAndSettle();

      expect(find.text('Entregado'), findsOneWidget);

      await getIt<DireccionRepository>().guardar(
        Direccion(
          id: 'direccion-actual-${order.id}',
          clienteId: client.id,
          calle: 'Calle nueva',
          numero: '99',
          ciudad: 'Ciudad nueva',
        ),
      );
      await getIt<EntregaRepository>().guardar(
        Entrega(
          id: 'entrega-${order.id}',
          pedidoId: order.id,
          direccionId: 'direccion-actual-${order.id}',
          direccionSnapshot: const DireccionSnapshot(
            calle: 'Calle histórica',
            numero: '12',
            ciudad: 'Ciudad histórica',
          ),
        ),
      );

      await tester.pumpWidget(
        MaterialApp(home: DeliveryTrackingPage(orderId: order.id)),
      );
      await tester.pumpAndSettle();

      expect(find.text('Estado del pedido'), findsOneWidget);
      expect(find.text('Entregado'), findsNWidgets(2));
      expect(find.text('Calle histórica 12, Ciudad histórica'), findsOneWidget);
      expect(find.textContaining('Calle nueva'), findsNothing);
    },
  );
}
