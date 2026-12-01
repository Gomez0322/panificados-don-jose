import 'dart:async';

import 'package:don_jose/domain/entities.dart';
import 'package:don_jose/domain/repositories.dart';

class InMemoryCartRepository implements CartRepository {
  final Map<String, List<CartItem>> _data = {};
  final Map<String, StreamController<List<CartItem>>> _controllers = {};

  StreamController<List<CartItem>> _controller(String uid) =>
      _controllers.putIfAbsent(uid, StreamController<List<CartItem>>.broadcast);

  List<CartItem> itemsFor(String uid) =>
      List.unmodifiable(_data[uid] ?? const <CartItem>[]);

  /// Simula un cambio hecho por el servidor (p. ej. el webhook vaciando el carrito).
  void serverSet(String uid, List<CartItem> items) {
    if (items.isEmpty) {
      _data.remove(uid);
    } else {
      _data[uid] = items;
    }
    _controller(uid).add(items);
  }

  @override
  Stream<List<CartItem>> watch(String uid) async* {
    yield itemsFor(uid);
    yield* _controller(uid).stream;
  }

  /// Como Firestore con el filtro de `hasPendingWrites`: guardar no "rebota".
  @override
  Future<void> save(String uid, List<CartItem> items) async {
    if (items.isEmpty) {
      _data.remove(uid);
    } else {
      _data[uid] = List.of(items);
    }
  }
}
