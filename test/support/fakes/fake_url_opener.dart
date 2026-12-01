import 'package:don_jose/presentation/services/url_opener.dart';

class FakeUrlOpener implements UrlOpener {
  bool result = true;
  final List<Uri> opened = [];

  @override
  Future<bool> abrir(Uri uri) async {
    opened.add(uri);
    return result;
  }
}
