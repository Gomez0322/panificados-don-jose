import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

/// Abre una URL fuera de la app (navegador / app de Mercado Pago).
abstract interface class UrlOpener {
  Future<bool> abrir(Uri uri);
}

class UrlLauncherOpener implements UrlOpener {
  const UrlLauncherOpener();

  @override
  Future<bool> abrir(Uri uri) async {
    try {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } on PlatformException {
      return false;
    }
  }
}
