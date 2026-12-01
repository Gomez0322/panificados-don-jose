import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:don_jose/presentation/widgets/bakery_loading_indicator.dart';

import '../../app/di/service_locator.dart';
import '../../domain/entities.dart';
import '../../domain/repositories.dart';

class AdminStockPage extends StatefulWidget {
  const AdminStockPage({super.key});

  @override
  State<AdminStockPage> createState() => _AdminStockPageState();
}

class _AdminStockPageState extends State<AdminStockPage> {
  late Future<_StockCatalog> _catalogFuture;

  @override
  void initState() {
    super.initState();
    _catalogFuture = _loadCatalog();
  }

  Future<_StockCatalog> _loadCatalog() async {
    final results = await Future.wait([
      getIt<ProductoRepository>().obtenerTodos(),
      getIt<StockRepository>().obtenerTodos(),
    ]);
    return _StockCatalog(
      products: results[0] as List<Producto>,
      stock: results[1] as List<Stock>,
    );
  }

  void _refresh() => setState(() => _catalogFuture = _loadCatalog());

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF9F5EF),
      appBar: AppBar(
        title: const Text('Gestionar stock'),
        leading: IconButton(
          onPressed: () => context.go('/admin'),
          icon: const Icon(Icons.arrow_back),
        ),
        actions: [
          IconButton(
            onPressed: _refresh,
            tooltip: 'Actualizar stock',
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: FutureBuilder<_StockCatalog>(
        future: _catalogFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: BakeryLoadingIndicator());
          }
          if (snapshot.hasError || !snapshot.hasData) {
            return const Center(child: Text('No pudimos cargar el stock.'));
          }
          return _buildStockList(snapshot.data!);
        },
      ),
    );
  }

  Widget _buildStockList(_StockCatalog catalog) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 30),
      children: [
        const Text(
          'Stock',
          style: TextStyle(
            color: Color(0xFF30251F),
            fontSize: 27,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Controlá las cantidades disponibles para cada producto.',
          style: TextStyle(color: Color(0xFF87766A)),
        ),
        const SizedBox(height: 20),
        if (catalog.products.isEmpty)
          const Center(child: Text('No hay productos registrados.'))
        else
          ...catalog.products.map(
            (product) => _StockCard(
              product: product,
              stock: _stockFor(catalog.stock, product.id),
              onIncrease: () => _changeStock(
                product,
                _stockFor(catalog.stock, product.id),
                1,
              ),
              onDecrease: () => _changeStock(
                product,
                _stockFor(catalog.stock, product.id),
                -1,
              ),
              onSet: () => _openQuantityDialog(
                product,
                _stockFor(catalog.stock, product.id),
              ),
            ),
          ),
      ],
    );
  }

  Stock? _stockFor(List<Stock> stock, String productId) {
    for (final item in stock) {
      if (item.productoId == productId) return item;
    }
    return null;
  }

  Future<void> _changeStock(Producto product, Stock? current, int delta) async {
    final currentQuantity = current?.cantidadDisponible ?? 0;
    final minimumQuantity = current?.cantidadReservada ?? 0;
    final nextQuantity = (currentQuantity + delta).clamp(
      minimumQuantity,
      999999,
    );
    await _saveStock(product, current, nextQuantity);
  }

  Future<void> _openQuantityDialog(Producto product, Stock? current) async {
    final controller = TextEditingController(
      text: '${current?.cantidadDisponible ?? 0}',
    );
    final quantity = await showDialog<int>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Stock de ${product.nombre}'),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Cantidad disponible'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(context, int.tryParse(controller.text)),
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (quantity == null || quantity < (current?.cantidadReservada ?? 0)) {
      if (quantity != null && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('La cantidad no puede ser menor al stock reservado.'),
          ),
        );
      }
      return;
    }
    await _saveStock(product, current, quantity);
  }

  Future<void> _saveStock(
    Producto product,
    Stock? current,
    int quantity,
  ) async {
    await getIt<StockRepository>().guardar(
      Stock(
        id: current?.id ?? 'stock-${product.id}',
        productoId: product.id,
        cantidadDisponible: quantity,
        cantidadReservada: current?.cantidadReservada ?? 0,
        ultimaActualizacion: DateTime.now(),
      ),
    );
    if (mounted) {
      _refresh();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Stock de ${product.nombre}: $quantity')),
      );
    }
  }
}

class _StockCatalog {
  const _StockCatalog({required this.products, required this.stock});

  final List<Producto> products;
  final List<Stock> stock;
}

class _StockCard extends StatelessWidget {
  const _StockCard({
    required this.product,
    required this.stock,
    required this.onIncrease,
    required this.onDecrease,
    required this.onSet,
  });

  final Producto product;
  final Stock? stock;
  final VoidCallback onIncrease;
  final VoidCallback onDecrease;
  final VoidCallback onSet;

  @override
  Widget build(BuildContext context) {
    final available = stock?.cantidadDisponible ?? 0;
    final lowStock = available <= product.stockMinimo;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              color: const Color(0xFFF6E4D7),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(
              Icons.inventory_2_outlined,
              color: Color(0xFFB9573F),
              size: 28,
            ),
          ),
          const SizedBox(width: 12),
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
                const SizedBox(height: 5),
                Text(
                  'Mínimo: ${product.stockMinimo}',
                  style: const TextStyle(
                    color: Color(0xFF87766A),
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  lowStock ? 'Stock bajo' : 'Stock disponible',
                  style: TextStyle(
                    color: lowStock
                        ? const Color(0xFFB84343)
                        : const Color(0xFF3A8D68),
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          Column(
            children: [
              Text(
                '$available',
                style: TextStyle(
                  color: lowStock
                      ? const Color(0xFFB84343)
                      : const Color(0xFFB9573F),
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const Text(
                'actual',
                style: TextStyle(color: Color(0xFF87766A), fontSize: 11),
              ),
            ],
          ),
          const SizedBox(width: 8),
          Column(
            children: [
              IconButton(
                onPressed: onIncrease,
                tooltip: 'Aumentar stock',
                icon: const Icon(
                  Icons.add_circle_outline,
                  color: Color(0xFF3A8D68),
                ),
              ),
              IconButton(
                onPressed: available > 0 ? onDecrease : null,
                tooltip: 'Disminuir stock',
                icon: const Icon(
                  Icons.remove_circle_outline,
                  color: Color(0xFFB84343),
                ),
              ),
            ],
          ),
          IconButton(
            onPressed: onSet,
            tooltip: 'Establecer cantidad',
            icon: const Icon(Icons.edit_outlined),
          ),
        ],
      ),
    );
  }
}
