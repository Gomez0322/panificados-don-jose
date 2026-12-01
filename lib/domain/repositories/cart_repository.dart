import '../entities.dart';

abstract interface class CartRepository {
  /// Emite el carrito del usuario cada vez que cambia en el servidor
  /// (por ejemplo cuando el backend lo vacía al confirmar una orden).
  Stream<List<CartItem>> watch(String uid);

  /// Reemplaza el carrito; una lista vacía lo elimina.
  Future<void> save(String uid, List<CartItem> items);
}
