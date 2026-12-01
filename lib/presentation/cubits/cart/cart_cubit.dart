import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../domain/entities.dart';
import '../../../domain/repositories.dart';
import '../../services/cart_service.dart';
import 'cart_state.dart';

/// Carrito en memoria (`CartService`) con persistencia opcional en Firestore.
/// Sin sesión funciona solo en memoria; al iniciar sesión (`bindUser`) fusiona el
/// carrito local con el guardado y se mantiene sincronizado en tiempo real.
class CartCubit extends Cubit<CartState> {
  CartCubit(
    this._cartService, {
    this._repository,
    this._productos,
  }) : super(const CartState()) {
    _sync();
  }

  static const _maxQuantity = 99;

  final CartService _cartService;
  final CartRepository? _repository;
  final ProductoRepository? _productos;
  StreamSubscription<List<CartItem>>? _subscription;
  String? _uid;
  List<CartItem>? _guestItems;

  void add(CartLineState line, {int quantity = 1}) {
    _cartService.add(line.product, quantity: quantity);
    _sync();
    _persist();
  }

  void updateQuantity(CartLineState line, int quantity) {
    _cartService.updateQuantity(line.product.id, quantity);
    _sync();
    _persist();
  }

  void remove(String productId) {
    _cartService.remove(productId);
    _sync();
    _persist();
  }

  void clear() {
    _cartService.clear();
    _sync();
    _persist();
  }

  /// Asocia el carrito a la sesión actual (`null` = sin sesión).
  Future<void> bindUser(String? uid) async {
    if (uid == _uid) return;
    await _subscription?.cancel();
    _subscription = null;
    final previous = _uid;
    _uid = uid;
    if (uid == null) {
      if (previous != null) {
        _cartService
            .clear(); // cierre de sesión: no dejar el carrito a la vista
        _sync();
      }
      return;
    }
    final repository = _repository;
    if (repository == null) return;
    _guestItems = _currentItems();
    _subscription = repository
        .watch(uid)
        .listen(
          (items) => unawaited(_onRemote(uid, items)),
          onError: (Object _) {},
        );
  }

  List<CartItem> _currentItems() => [
    for (final line in _cartService.lines)
      CartItem(productId: line.product.id, quantity: line.quantity),
  ];

  Future<void> _onRemote(String uid, List<CartItem> remote) async {
    final repository = _repository;
    if (uid != _uid || repository == null) return;
    var items = remote;
    final guest = _guestItems;
    _guestItems = null;
    if (guest != null && guest.isNotEmpty) {
      items = _merge(remote, guest);
      unawaited(repository.save(uid, items).catchError((Object _) {}));
    }
    await _hydrate(uid, items);
  }

  List<CartItem> _merge(List<CartItem> remote, List<CartItem> guest) {
    final quantities = <String, int>{};
    for (final item in [...remote, ...guest]) {
      final total = (quantities[item.productId] ?? 0) + item.quantity;
      quantities[item.productId] = total > _maxQuantity ? _maxQuantity : total;
    }
    return [
      for (final entry in quantities.entries)
        CartItem(productId: entry.key, quantity: entry.value),
    ];
  }

  Future<void> _hydrate(String uid, List<CartItem> items) async {
    final lines = <CartLine>[];
    for (final item in items) {
      var product = _cartService.productFor(item.productId);
      if (product == null) {
        try {
          product = await _productos?.obtenerPorId(item.productId);
        } on Object {
          product = null;
        }
      }
      if (product == null || !product.activo) continue;
      lines.add(CartLine(product: product, quantity: item.quantity));
    }
    if (uid != _uid || isClosed) return;
    _cartService.replaceAll(lines);
    _sync();
  }

  void _persist() {
    final uid = _uid;
    final repository = _repository;
    if (uid == null || repository == null) return;
    unawaited(repository.save(uid, _currentItems()).catchError((Object _) {}));
  }

  void _sync() {
    if (isClosed) return;
    final lines = _cartService.lines
        .map(
          (line) =>
              CartLineState(product: line.product, quantity: line.quantity),
        )
        .toList(growable: false);
    emit(CartState(lines: lines, itemCount: _cartService.itemCount));
  }

  @override
  Future<void> close() async {
    await _subscription?.cancel();
    return super.close();
  }
}
