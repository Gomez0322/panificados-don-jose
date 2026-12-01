import '../../../domain/entities.dart';

class CartState {
  const CartState({this.lines = const [], this.itemCount = 0});

  final List<CartLineState> lines;
  final int itemCount;

  double get total =>
      lines.fold(0, (sum, line) => sum + line.product.precio * line.quantity);
}

class CartLineState {
  const CartLineState({required this.product, required this.quantity});

  final Producto product;
  final int quantity;
}
