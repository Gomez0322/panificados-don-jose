import 'package:flutter_test/flutter_test.dart';
import 'package:don_jose/presentation/services/support_chatbot_service.dart';
import 'package:don_jose/presentation/services/support_chatbot_gateway.dart';

void main() {
  const chatbot = SupportChatbotService();

  group('SupportChatbotService', () {
    test('responde a saludos ignorando mayúsculas y acentos', () {
      expect(chatbot.responder('¡BUEN DÍA!'), contains('¡Hola!'));
    });

    test('explica cómo registrarse según los requisitos de la aplicación', () {
      final response = chatbot.responder('¿Cómo puedo crear una cuenta?');

      expect(response, contains('@gmail.com'));
      expect(response, contains('6 caracteres'));
    });

    test('indica cómo iniciar sesión', () {
      expect(
        chatbot.responder('¿Cómo inicio sesión?'),
        contains('Iniciar sesión'),
      );
    });

    test('no inventa una función de recuperación de contraseña', () {
      expect(
        chatbot.responder('Olvidé mi contraseña'),
        contains('no tiene una opción para restablecer'),
      );
      expect(
        chatbot.responder('¿Cómo recupero mi contraseña?'),
        contains('no está disponible actualmente'),
      );
    });

    test('orienta sobre catálogo y búsqueda', () {
      expect(
        chatbot.responder('¿Dónde veo los PRODUCTOS?'),
        contains('catálogo'),
      );
      expect(
        chatbot.responder('¿Cómo busco un producto?'),
        contains('campo de búsqueda'),
      );
      expect(
        chatbot.responder('¿Cómo filtro por categoría?'),
        contains('campo de búsqueda'),
      );
    });

    test('explica cómo usar el carrito', () {
      expect(
        chatbot.responder('¿Cómo agrego algo al carrito?'),
        contains('elegir la cantidad'),
      );
      expect(
        chatbot.responder('¿Cómo agrego un producto?'),
        contains('elegir la cantidad'),
      );
    });

    test('explica cómo confirmar una compra', () {
      final response = chatbot.responder('¿Cómo realizo un pedido?');

      expect(response, contains('iniciar sesión'));
      expect(response, contains('dirección de entrega'));
    });

    test('reconoce preguntas de seguimiento con texto acentuado', () {
      expect(
        chatbot.responder('¿DÓNDE está mi PEDÍDO?'),
        contains('seguimiento'),
      );
      expect(chatbot.responder('¿Cómo va mi pedido?'), contains('seguimiento'));
    });

    test('aclara que no existe una pantalla para editar el perfil', () {
      expect(
        chatbot.responder('¿Cómo edito mis datos personales?'),
        contains('no tiene actualmente una pantalla de perfil'),
      );
    });

    test('limita la respuesta administrativa al acceso autorizado', () {
      final response = chatbot.responder(
        '¿Cómo entro al panel de administración?',
      );

      expect(response, contains('rol de administrador'));
      expect(response, contains('iniciá sesión'));
    });

    test('responde a solicitudes generales de ayuda', () {
      expect(chatbot.responder('Necesito ayuda'), contains('Puedo orientarte'));
    });

    test('devuelve una alternativa para consultas vacías o desconocidas', () {
      final unknownResponse = chatbot.responder('¿Venden bicicletas?');

      expect(unknownResponse, isNotEmpty);
      expect(chatbot.responder('   '), unknownResponse);
    });

    test('usa las respuestas predefinidas si la callable falla', () async {
      const service = SupportChatbotService(gateway: _FailingChatbotGateway());

      expect(
        await service.responderConHistorial(
          mensaje: '¿Cómo busco un producto?',
          historial: const [],
        ),
        contains('campo de búsqueda'),
      );
    });
  });
}

class _FailingChatbotGateway implements SupportChatbotGateway {
  const _FailingChatbotGateway();

  @override
  Future<String> responder({
    required String message,
    required List<SupportChatbotHistoryEntry> history,
    required String fallbackResponse,
  }) async {
    throw const SupportChatbotException('unavailable');
  }
}
