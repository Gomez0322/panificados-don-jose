/// Línea persistida del carrito. Solo guarda ids y cantidades: los precios se
/// leen siempre de `productos` (y el backend los vuelve a calcular al crear la orden).
class CartItem {
  const CartItem({required this.productId, required this.quantity});

  final String productId;
  final int quantity;
}
