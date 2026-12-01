import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:don_jose/presentation/widgets/bakery_loading_indicator.dart';

import '../../app/di/service_locator.dart';
import '../../domain/repositories.dart';
import '../cubits/cart/cart_cubit.dart';
import '../cubits/cart/cart_state.dart';
import '../services/auth_service.dart';
import '../services/cart_service.dart';

class CartPage extends StatefulWidget {
  const CartPage({super.key});

  @override
  State<CartPage> createState() => _CartPageState();
}

class _CartPageState extends State<CartPage> {
  late Future<List<CartLine>> _linesFuture;
  @override
  void initState() {
    super.initState();
    _loadLines();
  }

  void _loadLines() {
    _linesFuture = _hydrateCartLines();
  }

  Future<List<CartLine>> _hydrateCartLines() async {
    final cartLines = getIt<CartService>().lines;
    final products = await Future.wait(
      cartLines.map(
        (line) => getIt<ProductoRepository>().obtenerPorId(line.product.id),
      ),
    );

    return [
      for (var index = 0; index < products.length; index++)
        if (products[index] != null)
          CartLine(
            product: products[index]!,
            quantity: cartLines[index].quantity,
          ),
    ];
  }

  double _subtotal(CartLine line) => line.product.precio * line.quantity;

  double _total(List<CartLine> lines) =>
      lines.fold(0, (total, line) => total + _subtotal(line));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF9F5EF),
      appBar: AppBar(
        title: const Text('Tu carrito'),
        leading: IconButton(
          onPressed: () => context.go('/'),
          icon: const Icon(Icons.arrow_back),
        ),
      ),
      body: FutureBuilder<List<CartLine>>(
        future: _linesFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: BakeryLoadingIndicator());
          }
          if (snapshot.hasError) {
            return const Center(child: Text('No pudimos cargar tu carrito.'));
          }
          final lines = snapshot.data ?? const <CartLine>[];
          if (lines.isEmpty) return _buildEmptyState();
          return _buildCart(lines);
        },
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.shopping_bag_outlined,
              color: Color(0xFFB9573F),
              size: 54,
            ),
            const SizedBox(height: 14),
            const Text(
              'Tu carrito está listo para llenarse',
              style: TextStyle(
                color: Color(0xFF30251F),
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Elegí algo rico y recién horneado para empezar.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Color(0xFF87766A)),
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: () => context.go('/productos'),
              child: const Text('Ver productos'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCart(List<CartLine> lines) {
    final total = _total(lines);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 30),
      children: [
        Text(
          '${context.watch<CartCubit>().state.itemCount} productos seleccionados',
          style: const TextStyle(color: Color(0xFF87766A), fontSize: 14),
        ),
        const SizedBox(height: 14),
        ...lines.map(_buildLine),
        const SizedBox(height: 22),
        _buildSummary(lines, total),
        const SizedBox(height: 18),
        FilledButton.icon(
          onPressed: () => _continuePurchase(),
          icon: const Icon(Icons.arrow_forward),
          label: const Text('Continuar con la compra'),
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFFB9573F),
            padding: const EdgeInsets.symmetric(vertical: 15),
          ),
        ),
      ],
    );
  }

  Widget _buildLine(CartLine line) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Row(
          children: [
            Container(
              width: 68,
              height: 68,
              decoration: BoxDecoration(
                color: const Color(0xFFE7B47E),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Icon(
                Icons.bakery_dining,
                color: Colors.white,
                size: 32,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    line.product.nombre,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFF30251F),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '\$${line.product.precio.toStringAsFixed(2)} c/u',
                    style: const TextStyle(
                      color: Color(0xFF87766A),
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 9),
                  _QuantityControls(
                    line: line,
                    onDecrease: () => _changeQuantity(line, line.quantity - 1),
                    onIncrease: () => _changeQuantity(line, line.quantity + 1),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                IconButton(
                  onPressed: () => _removeLine(line),
                  tooltip: 'Eliminar producto',
                  icon: const Icon(Icons.close, size: 18),
                ),
                Text(
                  '\$${_subtotal(line).toStringAsFixed(2)}',
                  style: const TextStyle(
                    color: Color(0xFFB9573F),
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSummary(List<CartLine> lines, double total) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFF30251F),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: [
          _SummaryRow(
            label: 'Subtotal',
            value: '\$${total.toStringAsFixed(2)}',
          ),
          const SizedBox(height: 10),
          const _SummaryRow(label: 'Envío', value: 'A calcular'),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 14),
            child: Divider(color: Color(0x665F5148)),
          ),
          _SummaryRow(
            label: 'Total',
            value: '\$${total.toStringAsFixed(2)}',
            emphasized: true,
          ),
        ],
      ),
    );
  }

  void _continuePurchase() {
    if (!getIt<AuthService>().isAuthenticated) {
      context.go('/login?redirect=${Uri.encodeComponent('/confirmar-pedido')}');
      return;
    }
    context.go('/confirmar-pedido');
  }

  void _removeLine(CartLine line) {
    context.read<CartCubit>().remove(line.product.id);
    setState(_loadLines);
  }

  void _changeQuantity(CartLine line, int quantity) {
    context.read<CartCubit>().updateQuantity(
      CartLineState(product: line.product, quantity: line.quantity),
      quantity,
    );
    _loadLines();
    setState(() {});
  }
}

class _QuantityControls extends StatelessWidget {
  const _QuantityControls({
    required this.line,
    required this.onDecrease,
    required this.onIncrease,
  });

  final CartLine line;
  final VoidCallback onDecrease;
  final VoidCallback onIncrease;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFF9F5EF),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            onPressed: line.quantity > 1 ? onDecrease : null,
            tooltip: 'Reducir cantidad',
            icon: const Icon(Icons.remove, size: 16),
          ),
          Text(
            '${line.quantity}',
            style: const TextStyle(
              color: Color(0xFF30251F),
              fontWeight: FontWeight.w700,
            ),
          ),
          IconButton(
            onPressed: onIncrease,
            tooltip: 'Aumentar cantidad',
            icon: const Icon(Icons.add, size: 16),
          ),
        ],
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.label,
    required this.value,
    this.emphasized = false,
  });

  final String label;
  final String value;
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      color: emphasized ? const Color(0xFFE6A15C) : const Color(0xFFE7D9CB),
      fontSize: emphasized ? 19 : 14,
      fontWeight: emphasized ? FontWeight.w800 : FontWeight.w500,
    );
    return Row(
      children: [
        Text(label, style: style),
        const Spacer(),
        Text(value, style: style),
      ],
    );
  }
}
