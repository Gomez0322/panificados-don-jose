import 'package:cloud_firestore/cloud_firestore.dart';

import '../../domain/entities.dart';
import '../../domain/repositories.dart';

/// Carrito persistido en `carritos/{uid}`. El documento solo contiene
/// `{items: [{productId, quantity}], updatedAt}`.
class FirestoreCartRepository implements CartRepository {
  FirestoreCartRepository([FirebaseFirestore? firestore])
    : _col = (firestore ?? FirebaseFirestore.instance).collection('carritos');

  final CollectionReference<Map<String, dynamic>> _col;

  static const maxQuantity = 99;

  List<CartItem> _itemsDesdeDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final raw = doc.data()?['items'];
    if (raw is! List) return const [];
    final items = <CartItem>[];
    for (final entry in raw) {
      if (entry is! Map) continue;
      final productId = entry['productId'];
      final quantity = entry['quantity'];
      if (productId is! String || productId.isEmpty || quantity is! num) {
        continue;
      }
      final amount = quantity.toInt();
      if (amount < 1) continue;
      items.add(
        CartItem(
          productId: productId,
          quantity: amount > maxQuantity ? maxQuantity : amount,
        ),
      );
    }
    return items;
  }

  @override
  Stream<List<CartItem>> watch(String uid) {
    // Se ignoran los snapshots de escrituras locales aún pendientes: así solo
    // reaccionamos a cambios del servidor (p. ej. el webhook vaciando el carrito)
    // y no hay "rebotes" de nuestras propias escrituras.
    return _col
        .doc(uid)
        .snapshots()
        .where((doc) => !doc.metadata.hasPendingWrites)
        .map(_itemsDesdeDoc);
  }

  @override
  Future<void> save(String uid, List<CartItem> items) {
    if (items.isEmpty) return _col.doc(uid).delete();
    return _col.doc(uid).set({
      'items': [
        for (final item in items)
          {'productId': item.productId, 'quantity': item.quantity},
      ],
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }
}
