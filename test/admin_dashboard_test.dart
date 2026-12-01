import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:don_jose/app/di/service_locator.dart';
import 'package:don_jose/domain/entities.dart';
import 'package:don_jose/domain/repositories.dart';
import 'package:don_jose/presentation/pages/admin_dashboard_page.dart';
import 'package:don_jose/presentation/services/auth_service.dart';

import 'support/in_memory/in_memory_audit_log_repository.dart';
import 'support/in_memory_setup.dart';

void main() {
  testWidgets('el administrador puede cargar el dashboard', (tester) async {
    registrarRepositoriosEnMemoria();
    configureDependencies();
    await getIt<AuthService>().cerrarSesion();

    final loggedIn = await getIt<AuthService>().iniciarSesion(
      email: 'admin@gmail.com',
      password: 'test-admin-password',
    );

    expect(loggedIn, AuthOperationResult.authenticated);
    expect(getIt<AuthService>().isAdministrator, isTrue);
    (getIt<AuditLogRepository>() as InMemoryAuditLogRepository).events.add(
      AuditEvent(
        id: 'audit-1',
        timestamp: DateTime(2026, 11, 30, 12),
        actorUid: 'admin-uid',
        accion: 'pedido.estado_cambiado',
        entidadId: 'pedido-1',
        detalle: const {'estadoNuevo': 'pagado'},
      ),
    );

    await tester.pumpWidget(const MaterialApp(home: AdminDashboardPage()));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Auditoría reciente'),
      300,
      scrollable: find.byType(Scrollable).first,
    );

    expect(find.text('Dashboard'), findsOneWidget);
    expect(find.text('Ventas del día'), findsOneWidget);
    expect(find.text('Pedidos pendientes'), findsOneWidget);
    expect(find.text('Auditoría reciente'), findsOneWidget);
    expect(find.textContaining('pedido · estado cambiado'), findsOneWidget);
  });
}
