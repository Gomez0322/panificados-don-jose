import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:don_jose/presentation/widgets/bakery_loading_indicator.dart';

import '../../app/di/service_locator.dart';
import '../../domain/entities.dart';
import '../../domain/repositories.dart';
import '../cubits/cart/cart_cubit.dart';
import '../cubits/cart/cart_state.dart';
import '../widgets/product_stock_badge.dart';

class ProductsPage extends StatefulWidget {
  const ProductsPage({this.initialCategoryId, super.key});

  final String? initialCategoryId;

  @override
  State<ProductsPage> createState() => _ProductsPageState();
}

class _ProductsPageState extends State<ProductsPage> {
  final _searchController = TextEditingController();
  late final Future<_CatalogData> _catalogFuture;
  String? _selectedCategoryId;
  String _searchQuery = '';
  bool _showFullCatalog = false;

  @override
  void initState() {
    super.initState();
    _selectedCategoryId = widget.initialCategoryId;
    _showFullCatalog = widget.initialCategoryId != null;
    _catalogFuture = _loadCatalog();
  }

  @override
  void didUpdateWidget(covariant ProductsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialCategoryId != widget.initialCategoryId) {
      _selectedCategoryId = widget.initialCategoryId;
      _showFullCatalog = widget.initialCategoryId != null;
    }
  }

  Future<_CatalogData> _loadCatalog() async {
    final results = await Future.wait([
      getIt<ProductoRepository>().obtenerTodos(),
      getIt<CategoriaRepository>().obtenerTodas(),
      getIt<StockRepository>().obtenerTodos(),
    ]);
    return _CatalogData(
      products: results[0] as List<Producto>,
      categories: results[1] as List<Categoria>,
      stock: results[2] as List<Stock>,
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF9F5EF),
      appBar: AppBar(
        title: const Text('Productos'),
        leading: IconButton(
          onPressed: () => context.go('/'),
          icon: const Icon(Icons.arrow_back),
        ),
        actions: [
          BlocBuilder<CartCubit, CartState>(
            builder: (context, cart) => IconButton(
              onPressed: () => context.go('/carrito'),
              tooltip: 'Abrir carrito',
              icon: Badge(
                isLabelVisible: cart.itemCount > 0,
                label: Text('${cart.itemCount}'),
                child: const Icon(Icons.shopping_bag_outlined),
              ),
            ),
          ),
        ],
      ),
      body: FutureBuilder<_CatalogData>(
        future: _catalogFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: BakeryLoadingIndicator());
          }
          if (snapshot.hasError || !snapshot.hasData) {
            return const Center(
              child: Text('No pudimos cargar los productos.'),
            );
          }
          return _buildCatalog(snapshot.data!);
        },
      ),
    );
  }

  Widget _buildCatalog(_CatalogData catalog) {
    final visibleProducts = catalog.products.where((product) {
      final matchesCategory =
          _selectedCategoryId == null ||
          product.categoriaId == _selectedCategoryId;
      final categoryName = _categoryNameFor(catalog.categories, product);
      final searchText =
          '${product.nombre} ${product.descripcion ?? ''} $categoryName'
              .toLowerCase();
      return matchesCategory && searchText.contains(_searchQuery);
    }).toList();

    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(child: _buildIntro()),
        SliverToBoxAdapter(child: _buildQuickOrder(catalog)),
        SliverToBoxAdapter(child: _buildCartSummary(catalog)),
        if (_showFullCatalog) ...[
          SliverToBoxAdapter(child: _buildCatalogHeading()),
          SliverToBoxAdapter(child: _buildCategoryFilters(catalog.categories)),
          if (visibleProducts.isEmpty)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: Text('No encontramos productos con esos filtros.'),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
              sliver: SliverGrid(
                delegate: SliverChildBuilderDelegate(
                  (context, index) => _ProductCard(
                    product: visibleProducts[index],
                    stock: _stockFor(catalog.stock, visibleProducts[index].id),
                  ),
                  childCount: visibleProducts.length,
                ),
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 320,
                  mainAxisExtent: 300,
                  crossAxisSpacing: 14,
                  mainAxisSpacing: 14,
                ),
              ),
            ),
        ],
      ],
    );
  }

  Widget _buildIntro() {
    return const Padding(
      padding: EdgeInsets.fromLTRB(20, 8, 20, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Todo lo que sale del horno',
            style: TextStyle(
              color: Color(0xFF30251F),
              fontSize: 26,
              fontWeight: FontWeight.w700,
            ),
          ),
          SizedBox(height: 6),
          Text(
            'Elegí tus favoritos y recibilos frescos en tu casa.',
            style: TextStyle(color: Color(0xFF87766A), fontSize: 14),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickOrder(_CatalogData catalog) {
    final matches = catalog.products.where((product) {
      if (!product.activo || _searchQuery.isEmpty) return false;
      final categoryName = _categoryNameFor(catalog.categories, product);
      return '${product.nombre} $categoryName'.toLowerCase().contains(
        _searchQuery,
      );
    }).toList();

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Armá tu pedido rápido',
            style: TextStyle(
              color: Color(0xFF30251F),
              fontSize: 20,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _searchController,
            onChanged: (value) =>
                setState(() => _searchQuery = value.trim().toLowerCase()),
            decoration: InputDecoration(
              hintText: 'Buscar productos...',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _searchQuery.isEmpty
                  ? null
                  : IconButton(
                      onPressed: () {
                        _searchController.clear();
                        setState(() => _searchQuery = '');
                      },
                      tooltip: 'Limpiar búsqueda',
                      icon: const Icon(Icons.close),
                    ),
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          if (_searchQuery.isNotEmpty) ...[
            const SizedBox(height: 8),
            _buildSearchResults(matches, catalog),
          ],
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () =>
                  setState(() => _showFullCatalog = !_showFullCatalog),
              icon: Icon(
                _showFullCatalog
                    ? Icons.expand_less
                    : Icons.storefront_outlined,
              ),
              label: Text(
                _showFullCatalog
                    ? 'Ocultar catálogo completo'
                    : 'Ver todos los productos',
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFFB9573F),
                side: const BorderSide(color: Color(0xFFB9573F)),
                padding: const EdgeInsets.symmetric(vertical: 13),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchResults(List<Producto> matches, _CatalogData catalog) {
    if (matches.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 14),
        child: Text(
          'No encontramos productos con esa búsqueda.',
          style: TextStyle(color: Color(0xFF87766A)),
        ),
      );
    }

    return Container(
      height: 248,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE9E0D7)),
      ),
      clipBehavior: Clip.antiAlias,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(vertical: 4),
        itemCount: matches.length,
        separatorBuilder: (_, _) => const Divider(height: 1, indent: 14),
        itemBuilder: (context, index) {
          final product = matches[index];
          final stock = _stockFor(catalog.stock, product.id);
          return BlocBuilder<CartCubit, CartState>(
            builder: (context, cart) {
              final quantityInCart = cart.lines
                  .where((line) => line.product.id == product.id)
                  .fold(0, (total, line) => total + line.quantity);
              final remaining =
                  (stock?.cantidadRealmenteDisponible ?? 0) - quantityInCart;
              return _QuickProductRow(
                product: product,
                categoryName: _categoryNameFor(catalog.categories, product),
                canAdd: remaining > 0,
                onAdd: remaining > 0
                    ? () {
                        context.read<CartCubit>().add(
                          CartLineState(product: product, quantity: 1),
                        );
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              '${product.nombre} agregado al carrito',
                            ),
                          ),
                        );
                      }
                    : null,
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildCartSummary(_CatalogData catalog) {
    return BlocBuilder<CartCubit, CartState>(
      builder: (context, cart) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFFE9E0D7)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Tu pedido',
                        style: TextStyle(
                          color: Color(0xFF30251F),
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Text(
                      '${cart.itemCount} productos',
                      style: const TextStyle(
                        color: Color(0xFF87766A),
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (cart.lines.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 10),
                    child: Text(
                      'Todavía no agregaste productos.',
                      style: TextStyle(color: Color(0xFF87766A)),
                    ),
                  )
                else
                  ...cart.lines.map(
                    (line) => _CartSummaryLine(
                      line: line,
                      stock: _stockFor(catalog.stock, line.product.id),
                      onDecrease: () => context
                          .read<CartCubit>()
                          .updateQuantity(line, line.quantity - 1),
                      onIncrease: () => context
                          .read<CartCubit>()
                          .updateQuantity(line, line.quantity + 1),
                      onRemove: () =>
                          context.read<CartCubit>().remove(line.product.id),
                    ),
                  ),
                const Divider(height: 24),
                Row(
                  children: [
                    const Text(
                      'Total',
                      style: TextStyle(
                        color: Color(0xFF30251F),
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      '\$${cart.total.toStringAsFixed(2)}',
                      key: const Key('quick-order-total'),
                      style: const TextStyle(
                        color: Color(0xFFB9573F),
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: () => context.go('/carrito'),
                    icon: const Icon(Icons.shopping_bag_outlined),
                    label: const Text('Ir al carrito'),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFFB9573F),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildCatalogHeading() {
    return const Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 8),
      child: Text(
        'Catálogo completo',
        style: TextStyle(
          color: Color(0xFF30251F),
          fontSize: 22,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  String _categoryNameFor(List<Categoria> categories, Producto product) {
    for (final category in categories) {
      if (category.id == product.categoriaId) return category.nombre;
    }
    return product.categoriaId;
  }

  Widget _buildCategoryFilters(List<Categoria> categories) {
    return SizedBox(
      height: 50,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
        scrollDirection: Axis.horizontal,
        children: [
          _categoryChip(label: 'Todos', categoryId: null),
          ...categories.map(
            (category) =>
                _categoryChip(label: category.nombre, categoryId: category.id),
          ),
        ],
      ),
    );
  }

  Widget _categoryChip({required String label, required String? categoryId}) {
    final selected = _selectedCategoryId == categoryId;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) => setState(() => _selectedCategoryId = categoryId),
        selectedColor: const Color(0xFFB9573F),
        labelStyle: TextStyle(
          color: selected ? Colors.white : const Color(0xFF6D5D52),
          fontWeight: FontWeight.w600,
        ),
        backgroundColor: Colors.white,
        side: BorderSide.none,
      ),
    );
  }

  Stock? _stockFor(List<Stock> stocks, String productId) {
    for (final stock in stocks) {
      if (stock.productoId == productId) return stock;
    }
    return null;
  }
}

class _QuickProductRow extends StatelessWidget {
  const _QuickProductRow({
    required this.product,
    required this.categoryName,
    required this.canAdd,
    required this.onAdd,
  });

  final Producto product;
  final String categoryName;
  final bool canAdd;
  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  product.nombre,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFF30251F),
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  categoryName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFF87766A),
                    fontSize: 12,
                  ),
                ),
                Text(
                  '\$${product.precio.toStringAsFixed(2)}',
                  style: const TextStyle(
                    color: Color(0xFFB9573F),
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 132,
            child: FilledButton(
              onPressed: onAdd,
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFB9573F),
                disabledBackgroundColor: const Color(0xFFD8CEC6),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
              ),
              child: Text(
                canAdd ? 'Agregar al carrito' : 'Sin stock',
                maxLines: 2,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CartSummaryLine extends StatelessWidget {
  const _CartSummaryLine({
    required this.line,
    required this.stock,
    required this.onDecrease,
    required this.onIncrease,
    required this.onRemove,
  });

  final CartLineState line;
  final Stock? stock;
  final VoidCallback onDecrease;
  final VoidCallback onIncrease;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final canIncrease =
        line.quantity < (stock?.cantidadRealmenteDisponible ?? 0);
    final subtotal = line.product.precio * line.quantity;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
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
                Text(
                  '\$${line.product.precio.toStringAsFixed(2)} c/u',
                  style: const TextStyle(
                    color: Color(0xFF87766A),
                    fontSize: 12,
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      onPressed: line.quantity > 1 ? onDecrease : null,
                      tooltip: 'Reducir cantidad',
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.remove, size: 18),
                    ),
                    Text(
                      '${line.quantity}',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    IconButton(
                      onPressed: canIncrease ? onIncrease : null,
                      tooltip: 'Aumentar cantidad',
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.add, size: 18),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 4),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              IconButton(
                onPressed: onRemove,
                tooltip: 'Eliminar producto',
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.delete_outline, size: 20),
              ),
              Text(
                '\$${subtotal.toStringAsFixed(2)}',
                style: const TextStyle(
                  color: Color(0xFFB9573F),
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ProductCard extends StatelessWidget {
  const _ProductCard({required this.product, required this.stock});

  final Producto product;
  final Stock? stock;

  @override
  Widget build(BuildContext context) {
    final available = stock?.cantidadRealmenteDisponible ?? 0;
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: () => context.go('/productos/${product.id}'),
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: const Color(0xFFE7B47E),
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: const Icon(
                    Icons.bakery_dining,
                    color: Colors.white,
                    size: 64,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                product.nombre,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Color(0xFF30251F),
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                product.descripcion ?? '',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Color(0xFF87766A), fontSize: 12),
              ),
              const SizedBox(height: 9),
              Row(
                children: [
                  Text(
                    '\$${product.precio.toStringAsFixed(2)}',
                    style: const TextStyle(
                      color: Color(0xFFB9573F),
                      fontWeight: FontWeight.w800,
                      fontSize: 17,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              ProductStockBadge(availableStock: available),
            ],
          ),
        ),
      ),
    );
  }
}

class _CatalogData {
  const _CatalogData({
    required this.products,
    required this.categories,
    required this.stock,
  });

  final List<Producto> products;
  final List<Categoria> categories;
  final List<Stock> stock;
}
