import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:don_jose/presentation/widgets/bakery_loading_indicator.dart';

import '../../app/di/service_locator.dart';
import '../../domain/entities.dart';
import '../../domain/repositories.dart';
import '../cubits/cart/cart_cubit.dart';
import '../cubits/cart/cart_state.dart';
import '../widgets/product_stock_badge.dart';

class ProductDetailPage extends StatefulWidget {
  const ProductDetailPage({required this.productId, super.key});

  final String productId;

  @override
  State<ProductDetailPage> createState() => _ProductDetailPageState();
}

class _ProductDetailPageState extends State<ProductDetailPage> {
  late final Future<_ProductDetailData> _detailFuture;
  int _quantity = 1;
  late final TextEditingController _quantityController;

  @override
  void initState() {
    super.initState();
    _quantityController = TextEditingController(text: '$_quantity');
    _detailFuture = _loadDetail();
  }

  @override
  void dispose() {
    _quantityController.dispose();
    super.dispose();
  }

  Future<_ProductDetailData> _loadDetail() async {
    final results = await Future.wait([
      getIt<ProductoRepository>().obtenerPorId(widget.productId),
      getIt<StockRepository>().obtenerPorProducto(widget.productId),
    ]);
    return _ProductDetailData(
      product: results[0] as Producto?,
      stock: results[1] as Stock?,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF9F5EF),
      appBar: AppBar(
        title: const Text('Detalle del producto'),
        leading: IconButton(
          onPressed: () => context.pop(),
          icon: const Icon(Icons.arrow_back),
        ),
        actions: [
          IconButton(
            onPressed: () => context.go('/carrito'),
            tooltip: 'Abrir carrito',
            icon: const Icon(Icons.shopping_bag_outlined),
          ),
        ],
      ),
      body: FutureBuilder<_ProductDetailData>(
        future: _detailFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: BakeryLoadingIndicator());
          }
          if (snapshot.hasError || !snapshot.hasData) {
            return const Center(child: Text('No pudimos cargar el producto.'));
          }
          final detail = snapshot.data!;
          if (detail.product == null) {
            return const Center(child: Text('Producto no encontrado'));
          }
          return _buildDetail(detail.product!, detail.stock);
        },
      ),
    );
  }

  Widget _buildDetail(Producto product, Stock? stock) {
    final availableStock = stock?.cantidadRealmenteDisponible ?? 0;
    final canAdd = availableStock > 0;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 32),
      children: [
        _buildProductImage(product),
        const SizedBox(height: 24),
        Text(
          product.nombre,
          style: const TextStyle(
            color: Color(0xFF30251F),
            fontSize: 28,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          product.descripcion ??
              'Un producto artesanal preparado por Panificados Don José.',
          style: const TextStyle(
            color: Color(0xFF87766A),
            fontSize: 16,
            height: 1.45,
          ),
        ),
        const SizedBox(height: 20),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              '\$${product.precio.toStringAsFixed(2)}',
              style: const TextStyle(
                color: Color(0xFFB9573F),
                fontSize: 25,
                fontWeight: FontWeight.w800,
              ),
            ),
            const Spacer(),
            ProductStockBadge(availableStock: availableStock),
          ],
        ),
        const SizedBox(height: 24),
        _buildQuantitySelector(availableStock),
        const SizedBox(height: 20),
        FilledButton.icon(
          onPressed: canAdd ? () => _addToCart(product, availableStock) : null,
          icon: const Icon(Icons.add_shopping_cart),
          label: Text(
            canAdd ? 'Agregar $_quantity al carrito' : 'Producto agotado',
          ),
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFFB9573F),
            disabledBackgroundColor: const Color(0xFFD8CEC6),
            padding: const EdgeInsets.symmetric(vertical: 15),
          ),
        ),
      ],
    );
  }

  Widget _buildProductImage(Producto product) {
    return Container(
      height: 270,
      decoration: BoxDecoration(
        color: const Color(0xFFE7B47E),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          const Icon(Icons.bakery_dining, color: Colors.white, size: 112),
          Positioned(
            left: 18,
            bottom: 16,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.88),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                child: Text(
                  product.categoriaId.toUpperCase(),
                  style: const TextStyle(
                    color: Color(0xFFB9573F),
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuantitySelector(int availableStock) {
    return Row(
      children: [
        const Text(
          'Cantidad',
          style: TextStyle(
            color: Color(0xFF30251F),
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
        const Spacer(),
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            children: [
              IconButton(
                onPressed: _quantity > 1
                    ? () => _setQuantity(_quantity - 1)
                    : null,
                tooltip: 'Reducir cantidad',
                icon: const Icon(Icons.remove),
              ),
              SizedBox(
                width: 48,
                child: TextField(
                  controller: _quantityController,
                  textAlign: TextAlign.center,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: const InputDecoration(
                    border: InputBorder.none,
                    contentPadding: EdgeInsets.zero,
                    isDense: true,
                  ),
                  style: const TextStyle(
                    color: Color(0xFF30251F),
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                  onTap: () {
                    _quantityController.selection = TextSelection(
                      baseOffset: 0,
                      extentOffset: _quantityController.text.length,
                    );
                  },
                  onChanged: (value) =>
                      _updateQuantityFromInput(value, availableStock),
                  onSubmitted: (_) => _commitQuantity(availableStock),
                ),
              ),
              IconButton(
                onPressed: _quantity < availableStock
                    ? () => _setQuantity(_quantity + 1)
                    : null,
                tooltip: 'Aumentar cantidad',
                icon: const Icon(Icons.add),
              ),
            ],
          ),
        ),
      ],
    );
  }

  void _updateQuantityFromInput(String value, int availableStock) {
    final parsed = int.tryParse(value);
    if (parsed == null) return;

    if (parsed > availableStock) {
      _setQuantity(availableStock);
    } else if (parsed > 0) {
      setState(() => _quantity = parsed);
    }
  }

  void _commitQuantity(int availableStock) {
    if (availableStock <= 0) return;
    final parsed = int.tryParse(_quantityController.text) ?? _quantity;
    final normalized = parsed < 1
        ? 1
        : parsed > availableStock
        ? availableStock
        : parsed;
    _setQuantity(normalized);
  }

  void _setQuantity(int quantity) {
    setState(() => _quantity = quantity);
    _quantityController.value = TextEditingValue(
      text: '$quantity',
      selection: TextSelection.collapsed(offset: '$quantity'.length),
    );
  }

  void _addToCart(Producto product, int availableStock) {
    _commitQuantity(availableStock);
    context.read<CartCubit>().add(
      CartLineState(product: product, quantity: _quantity),
      quantity: _quantity,
    );
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$_quantity ${product.nombre} agregado al carrito'),
      ),
    );
  }
}

class _ProductDetailData {
  const _ProductDetailData({required this.product, required this.stock});

  final Producto? product;
  final Stock? stock;
}
