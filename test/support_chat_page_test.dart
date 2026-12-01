import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:don_jose/presentation/pages/support_chat_page.dart';
import 'package:don_jose/presentation/services/support_chatbot_gateway.dart';

void main() {
  Future<void> pumpChatPage(WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(home: SupportChatPage()));
  }

  testWidgets('muestra el encabezado y el mensaje de bienvenida', (
    WidgetTester tester,
  ) async {
    await pumpChatPage(tester);

    expect(find.text('Asistente virtual'), findsOneWidget);
    expect(find.textContaining('¡Hola!'), findsOneWidget);
  });

  testWidgets(
    'envía consultas, muestra respuestas y conserva la conversación',
    (WidgetTester tester) async {
      await pumpChatPage(tester);
      final input = find.byType(TextField);

      await tester.enterText(input, '¿Cómo busco un producto?');
      await tester.pump();
      await tester.tap(find.byTooltip('Enviar mensaje'));
      await tester.pumpAndSettle();

      expect(find.text('¿Cómo busco un producto?'), findsOneWidget);
      expect(find.textContaining('campo de búsqueda'), findsOneWidget);

      await tester.enterText(input, 'Olvidé mi contraseña');
      await tester.testTextInput.receiveAction(TextInputAction.send);
      await tester.pumpAndSettle();

      expect(find.text('¿Cómo busco un producto?'), findsOneWidget);
      expect(find.text('Olvidé mi contraseña'), findsOneWidget);
      expect(
        find.textContaining('no está disponible actualmente'),
        findsOneWidget,
      );
    },
  );

  testWidgets('muestra el estado de escritura mientras espera la respuesta', (
    WidgetTester tester,
  ) async {
    final response = Completer<String>();
    await tester.pumpWidget(
      MaterialApp(
        home: SupportChatPage(gateway: _PendingChatbotGateway(response.future)),
      ),
    );

    await tester.enterText(find.byType(TextField), '¿Qué horarios tienen?');
    await tester.pump();
    await tester.tap(find.byTooltip('Enviar mensaje'));
    await tester.pump();

    expect(find.text('Escribiendo...'), findsOneWidget);

    response.complete('No tengo los horarios confirmados.');
    await tester.pumpAndSettle();
    expect(find.text('No tengo los horarios confirmados.'), findsOneWidget);
  });

  testWidgets('ignora mensajes vacíos y desactiva el envío', (
    WidgetTester tester,
  ) async {
    await pumpChatPage(tester);

    final sendButton = tester.widget<IconButton>(
      find.ancestor(
        of: find.byTooltip('Enviar mensaje'),
        matching: find.byType(IconButton),
      ),
    );
    expect(sendButton.onPressed, isNull);

    await tester.enterText(find.byType(TextField), '   ');
    await tester.pump();
    expect(
      tester
          .widget<IconButton>(
            find.ancestor(
              of: find.byTooltip('Enviar mensaje'),
              matching: find.byType(IconButton),
            ),
          )
          .onPressed,
      isNull,
    );
  });

  testWidgets('se adapta a pantallas móviles y de escritorio', (
    WidgetTester tester,
  ) async {
    tester.view
      ..physicalSize = const Size(375, 812)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await pumpChatPage(tester);
    expect(tester.takeException(), isNull);

    tester.view.physicalSize = const Size(1440, 900);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}

class _PendingChatbotGateway implements SupportChatbotGateway {
  const _PendingChatbotGateway(this.response);

  final Future<String> response;

  @override
  Future<String> responder({
    required String message,
    required List<SupportChatbotHistoryEntry> history,
    required String fallbackResponse,
  }) {
    return response;
  }
}
