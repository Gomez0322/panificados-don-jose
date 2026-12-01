import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:don_jose/app/di/service_locator.dart';
import 'package:don_jose/app/router/app_router.dart';
import 'package:don_jose/main.dart';
import 'package:don_jose/presentation/cubits/auth/auth_cubit.dart';
import 'package:don_jose/presentation/pages/home_page.dart';
import 'package:don_jose/presentation/pages/support_chat_page.dart';
import 'package:don_jose/presentation/services/auth_service.dart';
import 'package:don_jose/presentation/services/cart_service.dart';

import 'support/in_memory_setup.dart';

void main() {
  testWidgets('busca por categoría y actualiza el resumen del pedido en vivo', (
    WidgetTester tester,
  ) async {
    registrarRepositoriosEnMemoria();
    configureDependencies();
    getIt<CartService>().clear();
    appRouter.go('/productos');
    addTearDown(() => appRouter.go('/'));

    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();

    final search = find.byType(TextField);
    await tester.enterText(search, 'Panes');
    await tester.pumpAndSettle();

    expect(find.text('Pan de masa madre'), findsOneWidget);
    expect(find.text('Agregar al carrito'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Agregar al carrito'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(find.byKey(const Key('quick-order-total'))).data,
      '\$4.50',
    );

    final increaseButton = find.byTooltip('Aumentar cantidad');
    await tester.dragFrom(const Offset(790, 300), const Offset(0, -350));
    await tester.pumpAndSettle();
    await tester.tap(increaseButton);
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(find.byKey(const Key('quick-order-total'))).data,
      '\$9.00',
    );

    final removeButton = find.byTooltip('Eliminar producto');
    await tester.ensureVisible(removeButton);
    await tester.tap(removeButton);
    await tester.pumpAndSettle();
    expect(find.text('Todavía no agregaste productos.'), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const Key('quick-order-total'))).data,
      '\$0.00',
    );

    final allProductsButton = find.text('Ver todos los productos');
    await tester.ensureVisible(allProductsButton);
    await tester.tap(allProductsButton);
    await tester.pumpAndSettle();
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -900));
    await tester.pumpAndSettle();
    expect(find.text('Catálogo completo'), findsOneWidget);
  });

  testWidgets('La pantalla de inicio navega a productos y carrito', (
    WidgetTester tester,
  ) async {
    registrarRepositoriosEnMemoria();
    configureDependencies();
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();

    expect(find.text('Don José'), findsOneWidget);
    expect(find.text('Iniciar sesión'), findsOneWidget);
    expect(find.text('Mis pedidos'), findsOneWidget);
    expect(find.text('Los productos más pedidos de la casa'), findsOneWidget);
    expect(find.byTooltip('Abrir asistente Stark'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Ver productos'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Ver productos'));
    await tester.pumpAndSettle();
    expect(find.text('Productos'), findsOneWidget);

    await tester.tap(find.byTooltip('Abrir carrito'));
    await tester.pumpAndSettle();
    expect(find.text('Tu carrito'), findsOneWidget);
  });

  testWidgets('una categoría de Home abre el catálogo filtrado', (
    WidgetTester tester,
  ) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view
      ..physicalSize = const Size(390, 844)
      ..devicePixelRatio = 1;
    registrarRepositoriosEnMemoria();
    configureDependencies();
    await getIt<AuthService>().cerrarSesion();
    appRouter.go('/');

    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();

    final panesCategory = find.text('Panes');
    await tester.ensureVisible(panesCategory);
    await tester.tap(panesCategory);
    await tester.pumpAndSettle();

    expect(find.text('Productos'), findsOneWidget);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -900));
    await tester.pumpAndSettle();

    expect(find.text('Catálogo completo'), findsOneWidget);
    expect(find.text('Pan de masa madre'), findsOneWidget);
    expect(find.text('Medialunas de manteca'), findsNothing);
  });

  testWidgets('un producto destacado abre su ficha', (
    WidgetTester tester,
  ) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view
      ..physicalSize = const Size(390, 844)
      ..devicePixelRatio = 1;
    registrarRepositoriosEnMemoria();
    configureDependencies();
    await getIt<AuthService>().cerrarSesion();
    appRouter.go('/');

    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -1200));
    await tester.pumpAndSettle();

    final featuredProduct = find.text('Pan de masa madre');
    await tester.ensureVisible(featuredProduct);
    await tester.tap(featuredProduct);
    await tester.pumpAndSettle();

    expect(find.text('Detalle del producto'), findsOneWidget);
    expect(find.text('Pan de masa madre'), findsOneWidget);
  });

  testWidgets(
    'el acceso al asistente abre soporte y permite volver al inicio',
    (WidgetTester tester) async {
      registrarRepositoriosEnMemoria();
      configureDependencies();
      await getIt<AuthService>().cerrarSesion();
      appRouter.go('/');

      await tester.pumpWidget(const MyApp());
      await tester.pumpAndSettle();

      final assistantButton = find.byTooltip('Abrir asistente Stark');
      expect(assistantButton, findsOneWidget);
      expect(find.text('Asistente virtual'), findsNothing);

      await tester.tap(assistantButton);
      await tester.pumpAndSettle();

      expect(find.byType(SupportChatPage), findsOneWidget);
      expect(find.text('Asistente virtual'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.arrow_back));
      await tester.pumpAndSettle();

      expect(find.byType(HomePage), findsOneWidget);
      expect(find.text('Los productos más pedidos de la casa'), findsOneWidget);
    },
  );

  testWidgets('Home se adapta a móvil y escritorio sin overflow', (
    WidgetTester tester,
  ) async {
    registrarRepositoriosEnMemoria();
    configureDependencies();
    await getIt<AuthService>().cerrarSesion();
    appRouter.go('/');
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    for (final size in [const Size(390, 844), const Size(1440, 900)]) {
      tester.view
        ..physicalSize = size
        ..devicePixelRatio = 1;
      appRouter.go('/');
      await tester.pumpWidget(const MyApp());
      await tester.pumpAndSettle();

      expect(find.byTooltip('Abrir asistente Stark'), findsOneWidget);
      expect(find.text('Mis pedidos'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.drag(find.byType(CustomScrollView), const Offset(0, -500));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('la cantidad del producto se puede escribir y respeta el stock', (
    WidgetTester tester,
  ) async {
    registrarRepositoriosEnMemoria();
    configureDependencies();
    appRouter.go('/productos/pan-masa-madre');

    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();

    expect(find.text('Pan de masa madre'), findsOneWidget);
    final quantityField = find.byType(TextField);
    await tester.enterText(quantityField, '12');
    await tester.pump();
    expect(tester.widget<TextField>(quantityField).controller!.text, '12');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(find.text('Agregar 12 al carrito'), findsOneWidget);

    await tester.tap(quantityField);
    await tester.enterText(quantityField, '21');
    await tester.pump();
    expect(tester.widget<TextField>(quantityField).controller!.text, '20');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(find.text('Agregar 20 al carrito'), findsOneWidget);

    await tester.tap(find.byTooltip('Reducir cantidad'));
    await tester.pump();
    expect(tester.widget<TextField>(quantityField).controller!.text, '19');
  });

  testWidgets(
    'registro sin verificación inicia sesión y permite cerrar sesión',
    (WidgetTester tester) async {
      registrarRepositoriosEnMemoria();
      configureDependencies();
      await getIt<AuthService>().cerrarSesion();
      appRouter.go('/');
      await tester.pumpWidget(const MyApp());
      await tester.pumpAndSettle();

      final authCubit = tester.element(find.byType(HomePage)).read<AuthCubit>();
      final email = 'lucia${DateTime.now().microsecondsSinceEpoch}@gmail.com';
      await authCubit.register(
        nombre: 'Lucía Gómez',
        email: email,
        password: 'secreto123',
      );
      await tester.pumpAndSettle();

      expect(find.text('Hola, Lucía Gómez'), findsOneWidget);
      expect(find.text('Iniciar sesión'), findsNothing);
      expect(authCubit.state.isAuthenticated, isTrue);

      await tester.tap(find.byTooltip('Cerrar sesión'));
      await tester.pumpAndSettle();

      expect(authCubit.state.isAuthenticated, isFalse);
      expect(find.byTooltip('Cerrar sesión'), findsNothing);
    },
  );

  testWidgets('la portada muestra el pie con sus tres secciones en móvil', (
    WidgetTester tester,
  ) async {
    registrarRepositoriosEnMemoria();
    configureDependencies();
    await getIt<AuthService>().cerrarSesion();
    appRouter.go('/');
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;

    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -1800));
    await tester.pumpAndSettle();

    expect(find.text('Contactos'), findsOneWidget);
    expect(find.text('Información'), findsOneWidget);
    expect(find.text('Enlaces'), findsOneWidget);
    expect(find.text('Consultar mis pedidos'), findsOneWidget);

    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  });
}
