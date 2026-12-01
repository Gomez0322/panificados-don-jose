import 'package:flutter/foundation.dart' show debugPrint, kDebugMode;

import 'support_chatbot_gateway.dart';

class SupportChatbotService {
  const SupportChatbotService({this.gateway});

  final SupportChatbotGateway? gateway;

  static const _fallbackResponse =
      'No reconocí la consulta. Puedo ayudarte con registro, inicio de sesión, '
      'productos, carrito, pedidos, seguimiento y acceso administrativo.';

  static const _rules = <_ChatbotRule>[
    _ChatbotRule(
      keywords: [
        'administracion',
        'administrador',
        'admin',
        'panel administrativo',
      ],
      response:
          'El panel administrativo está reservado para usuarios autenticados '
          'con rol de administrador. Si tu cuenta tiene ese permiso, iniciá '
          'sesión para acceder.',
    ),
    _ChatbotRule(
      keywords: [
        'recuperar contrasena',
        'recupero contrasena',
        'recupero mi contrasena',
        'como recupero mi contrasena',
        'olvide mi contrasena',
        'olvide contrasena',
        'olvide la contrasena',
        'no recuerdo mi contrasena',
        'restablecer contrasena',
        'cambiar contrasena',
        'recuperar clave',
        'olvide mi clave',
        'restablecer clave',
      ],
      response:
          'La aplicación todavía no tiene una opción para restablecer la '
          'contraseña; esa opción no está disponible actualmente.',
    ),
    _ChatbotRule(
      keywords: [
        'seguimiento',
        'estado del pedido',
        'estado de mi pedido',
        'donde esta mi pedido',
        'donde esta el pedido',
        'ver mi pedido',
        'como va mi pedido',
        'consultar pedido',
        'rastrear pedido',
        'mi entrega',
        'en camino',
      ],
      response:
          'En “Mis pedidos” podés abrir el seguimiento para consultar el '
          'estado de entrega, la dirección y la fecha estimada, si está '
          'informada.',
    ),
    _ChatbotRule(
      keywords: [
        'buscar',
        'busco',
        'busqueda',
        'encontrar producto',
        'filtrar productos',
        'filtrar por categoria',
        'filtro por categoria',
      ],
      response:
          'En “Productos” usá el campo de búsqueda para encontrar productos '
          'por nombre o descripción. También podés filtrar por categoría.',
    ),
    _ChatbotRule(
      keywords: [
        'perfil',
        'mis datos',
        'datos personales',
        'editar mis datos',
        'actualizar mis datos',
        'mi cuenta',
      ],
      response:
          'La aplicación no tiene actualmente una pantalla de perfil para '
          'editar tus datos personales. La dirección de entrega se completa '
          'al confirmar un pedido.',
    ),
    _ChatbotRule(
      keywords: [
        'registro',
        'registrarme',
        'registrar',
        'crear cuenta',
        'crear una cuenta',
        'nueva cuenta',
        'cuenta nueva',
      ],
      response:
          'Para registrarte, elegí “Registrate” en la pantalla de inicio de '
          'sesión e ingresá tu nombre, un correo @gmail.com y una contraseña '
          'de al menos 6 caracteres.',
    ),
    _ChatbotRule(
      keywords: [
        'inicio de sesion',
        'inicio sesion',
        'iniciar sesion',
        'iniciar',
        'entrar',
        'entro',
        'ingresar',
        'acceder',
        'login',
      ],
      response:
          'En “Iniciar sesión” ingresá el correo @gmail.com y la contraseña '
          'de tu cuenta. Si todavía no tenés una, podés registrarte desde esa '
          'misma pantalla.',
    ),
    _ChatbotRule(
      keywords: [
        'carrito',
        'agregar al carrito',
        'anadir al carrito',
        'sacar del carrito',
        'quitar del carrito',
        'agregar producto',
        'agregar',
        'agrego',
        'anadir',
        'anado',
      ],
      response:
          'Desde el detalle de un producto podés elegir la cantidad y '
          'agregarlo al carrito. En el carrito podés cambiar cantidades, '
          'quitar productos y revisar el total.',
    ),
    _ChatbotRule(
      keywords: [
        'hacer un pedido',
        'realizar un pedido',
        'confirmar pedido',
        'como compro',
        'comprar',
        'pagar',
        'pedido',
        'compra',
      ],
      response:
          'Agregá productos al carrito y elegí “Continuar con la compra”. '
          'Necesitás iniciar sesión para confirmar el pedido; luego completás '
          'la dirección de entrega y elegís un método de pago disponible.',
    ),
    _ChatbotRule(
      keywords: ['catalogo', 'productos', 'producto', 'ver productos'],
      response:
          'En “Productos” podés explorar el catálogo, ver precios y '
          'disponibilidad, filtrar por categoría y abrir el detalle de cada '
          'producto.',
    ),
    _ChatbotRule(
      keywords: [
        'hola',
        'buenas',
        'buen dia',
        'buenas tardes',
        'buenas noches',
        'saludos',
      ],
      response:
          '¡Hola! Puedo ayudarte a usar el catálogo, tu cuenta, el carrito '
          'y tus pedidos. ¿Qué necesitás?',
    ),
    _ChatbotRule(
      keywords: [
        'ayuda',
        'ayudame',
        'como funciona',
        'que puedo consultar',
        'necesito ayuda',
        'soporte',
      ],
      response:
          'Puedo orientarte sobre registro, inicio de sesión, catálogo y '
          'búsqueda de productos, carrito, compras, seguimiento de pedidos y '
          'acceso administrativo.',
    ),
  ];

  static const _accentReplacements = <String, String>{
    'á': 'a',
    'à': 'a',
    'ä': 'a',
    'â': 'a',
    'é': 'e',
    'è': 'e',
    'ë': 'e',
    'ê': 'e',
    'í': 'i',
    'ì': 'i',
    'ï': 'i',
    'î': 'i',
    'ó': 'o',
    'ò': 'o',
    'ö': 'o',
    'ô': 'o',
    'ú': 'u',
    'ù': 'u',
    'ü': 'u',
    'û': 'u',
    'ñ': 'n',
  };

  String responder(String mensaje) {
    final normalizedMessage = _normalizar(mensaje);
    if (normalizedMessage.isEmpty) return _fallbackResponse;

    for (final rule in _rules) {
      if (rule.keywords.any(
        (keyword) => _contieneFrase(normalizedMessage, keyword),
      )) {
        return rule.response;
      }
    }

    return _fallbackResponse;
  }

  Future<String> responderConHistorial({
    required String mensaje,
    required List<SupportChatbotHistoryEntry> historial,
  }) async {
    final remoteGateway = gateway;
    if (remoteGateway == null) return responder(mensaje);

    try {
      return await remoteGateway.responder(
        message: mensaje,
        history: historial,
        fallbackResponse: responder(mensaje),
      );
    } on SupportChatbotException catch (error) {
      if (kDebugMode) {
        debugPrint(
          'SupportChatbotService using predefined fallback: '
          'code=${error.code}',
        );
      }
      return responder(mensaje);
    }
  }

  String _normalizar(String mensaje) {
    var normalized = mensaje.toLowerCase();
    for (final replacement in _accentReplacements.entries) {
      normalized = normalized.replaceAll(replacement.key, replacement.value);
    }

    return normalized
        .replaceAll(RegExp(r'[\u0300-\u036f]'), '')
        .replaceAll(RegExp(r'[^a-z0-9\s]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  bool _contieneFrase(String mensaje, String frase) {
    return mensaje == frase ||
        mensaje.startsWith('$frase ') ||
        mensaje.endsWith(' $frase') ||
        mensaje.contains(' $frase ');
  }
}

class _ChatbotRule {
  const _ChatbotRule({required this.keywords, required this.response});

  final List<String> keywords;
  final String response;
}
