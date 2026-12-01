import '../../domain/entities.dart';

class CartService {
  final Map<String, int> _quantities = {};
  final Map<String, Producto> _products = {};

  int get itemCount =>
      _quantities.values.fold(0, (total, quantity) => total + quantity);

  void add(Producto product, {int quantity = 1}) {
    _products[product.id] = product;
    _quantities.update(
      product.id,
      (current) => current + quantity,
      ifAbsent: () => quantity,
    );
  }

  void updateQuantity(String productId, int quantity) {
    if (!_quantities.containsKey(productId)) return;
    if (quantity <= 0) {
      _quantities.remove(productId);
      _products.remove(productId);
      return;
    }
    _quantities[productId] = quantity;
  }

  void remove(String productId) {
    _quantities.remove(productId);
    _products.remove(productId);
  }

  void clear() {
    _quantities.clear();
    _products.clear();
  }

  int quantityFor(String productId) => _quantities[productId] ?? 0;

  /// Producto ya conocido (evita volver a leerlo de Firestore al sincronizar).
  Producto? productFor(String productId) => _products[productId];

  /// Reemplaza todo el contenido (usado al sincronizar con el carrito remoto).
  void replaceAll(Iterable<CartLine> lines) {
    clear();
    for (final line in lines) {
      _products[line.product.id] = line.product;
      _quantities[line.product.id] = line.quantity;
    }
  }

  List<CartLine> get lines => [
    for (final entry in _quantities.entries)
      CartLine(product: _products[entry.key]!, quantity: entry.value),
  ];
}

class CartLine {
  const CartLine({required this.product, required this.quantity});

  final Producto product;
  final int quantity;
}
