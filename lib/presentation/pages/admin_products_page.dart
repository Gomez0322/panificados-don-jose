import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:don_jose/presentation/widgets/bakery_loading_indicator.dart';

import '../../app/di/service_locator.dart';
import '../../domain/entities.dart';
import '../../domain/repositories.dart';

class AdminProductsPage extends StatefulWidget {
  const AdminProductsPage({super.key});

  @override
  State<AdminProductsPage> createState() => _AdminProductsPageState();
}

class _AdminProductsPageState extends State<AdminProductsPage> {
  final _searchController = TextEditingController();
  late Future<_ProductCatalog> _catalogFuture;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _catalogFuture = _loadCatalog();
    _searchController.addListener(
      () =>
          setState(() => _query = _searchController.text.trim().toLowerCase()),
    );
  }

  Future<_ProductCatalog> _loadCatalog() async {
    final results = await Future.wait([
      getIt<ProductoRepository>().obtenerTodos(),
      getIt<CategoriaRepository>().obtenerTodas(),
      getIt<StockRepository>().obtenerTodos(),
    ]);
    return _ProductCatalog(
      products: results[0] as List<Producto>,
      categories: results[1] as List<Categoria>,
      stock: results[2] as List<Stock>,
    );
  }

  void _refresh() => setState(() => _catalogFuture = _loadCatalog());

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
        title: const Text('Gestionar productos'),
        leading: IconButton(
          onPressed: () => context.go('/admin'),
          icon: const Icon(Icons.arrow_back),
        ),
        actions: [
          IconButton(
            onPressed: () => _openProductForm(),
            tooltip: 'Crear producto',
            icon: const Icon(Icons.add_box_outlined),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openProductForm(),
        backgroundColor: const Color(0xFFB9573F),
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('Crear producto'),
      ),
      body: FutureBuilder<_ProductCatalog>(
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

  Widget _buildCatalog(_ProductCatalog catalog) {
    final products = catalog.products.where((product) {
      final searchable = '${product.nombre} ${product.descripcion ?? ''}'
          .toLowerCase();
      return searchable.contains(_query);
    }).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 100),
      children: [
        const Text(
          'Catálogo',
          style: TextStyle(
            color: Color(0xFF30251F),
            fontSize: 27,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Creá, actualizá y controlá el stock de tus productos.',
          style: TextStyle(color: Color(0xFF87766A)),
        ),
        const SizedBox(height: 18),
        TextField(
          controller: _searchController,
          decoration: InputDecoration(
            hintText: 'Buscar producto',
            prefixIcon: const Icon(Icons.search),
            suffixIcon: _query.isEmpty
                ? null
                : IconButton(
                    onPressed: _searchController.clear,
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
        const SizedBox(height: 18),
        if (products.isEmpty)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(
              child: Text('No hay productos que coincidan con la búsqueda.'),
            ),
          )
        else
          ...products.map(
            (product) => _ProductAdminCard(
              product: product,
              stock: _stockFor(catalog.stock, product.id),
              categoryName: _categoryName(
                catalog.categories,
                product.categoriaId,
              ),
              onEdit: () => _openProductForm(product: product),
              onDelete: () => _deleteProduct(product),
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

  String _categoryName(List<Categoria> categories, String categoryId) {
    for (final category in categories) {
      if (category.id == categoryId) return category.nombre;
    }
    return 'Sin categoría';
  }

  Future<void> _openProductForm({Producto? product}) async {
    final catalog = await _catalogFuture;
    if (!mounted) return;
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => _ProductFormDialog(
        product: product,
        categories: catalog.categories,
        stock: _stockFor(catalog.stock, product?.id ?? ''),
      ),
    );
    if (saved == true && mounted) _refresh();
  }

  Future<void> _deleteProduct(Producto product) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Eliminar producto'),
        content: Text(
          '¿Querés eliminar ${product.nombre}? Esta acción también eliminará su stock.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final stock = await getIt<StockRepository>().obtenerPorProducto(product.id);
    if ((stock?.cantidadReservada ?? 0) > 0) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'No se puede eliminar un producto con pedidos activos.',
            ),
          ),
        );
      }
      return;
    }
    await getIt<ProductoRepository>().eliminar(product.id);
    if (stock != null) await getIt<StockRepository>().eliminar(stock.id);
    if (mounted) {
      _refresh();
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Producto eliminado')));
    }
  }
}

class _ProductCatalog {
  const _ProductCatalog({
    required this.products,
    required this.categories,
    required this.stock,
  });

  final List<Producto> products;
  final List<Categoria> categories;
  final List<Stock> stock;
}

class _ProductAdminCard extends StatelessWidget {
  const _ProductAdminCard({
    required this.product,
    required this.stock,
    required this.categoryName,
    required this.onEdit,
    required this.onDelete,
  });

  final Producto product;
  final Stock? stock;
  final String categoryName;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final available = stock?.cantidadRealmenteDisponible ?? 0;
    final lowStock = available <= product.stockMinimo;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              color: const Color(0xFFE7B47E),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(
              Icons.bakery_dining,
              color: Colors.white,
              size: 30,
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
                const SizedBox(height: 4),
                Text(
                  categoryName,
                  style: const TextStyle(
                    color: Color(0xFF87766A),
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  'Stock: $available${lowStock ? ' · Bajo' : ''}',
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
              IconButton(
                onPressed: onEdit,
                tooltip: 'Editar producto',
                icon: const Icon(Icons.edit_outlined),
              ),
              IconButton(
                onPressed: onDelete,
                tooltip: 'Eliminar producto',
                icon: const Icon(
                  Icons.delete_outline,
                  color: Color(0xFFB84343),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ProductFormDialog extends StatefulWidget {
  const _ProductFormDialog({
    this.product,
    required this.categories,
    this.stock,
  });

  final Producto? product;
  final List<Categoria> categories;
  final Stock? stock;

  @override
  State<_ProductFormDialog> createState() => _ProductFormDialogState();
}

class _ProductFormDialogState extends State<_ProductFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _priceController;
  late final TextEditingController _minimumStockController;
  late final TextEditingController _availableStockController;
  String? _categoryId;
  bool _active = true;

  @override
  void initState() {
    super.initState();
    final product = widget.product;
    _nameController = TextEditingController(text: product?.nombre);
    _descriptionController = TextEditingController(text: product?.descripcion);
    _priceController = TextEditingController(text: product?.precio.toString());
    _minimumStockController = TextEditingController(
      text: product?.stockMinimo.toString() ?? '0',
    );
    _availableStockController = TextEditingController(
      text: widget.stock?.cantidadDisponible.toString() ?? '0',
    );
    _categoryId =
        product?.categoriaId ??
        (widget.categories.isEmpty ? null : widget.categories.first.id);
    _active = product?.activo ?? true;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _priceController.dispose();
    _minimumStockController.dispose();
    _availableStockController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.product != null;
    return AlertDialog(
      title: Text(editing ? 'Editar producto' : 'Crear producto'),
      content: SizedBox(
        width: 440,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              children: [
                TextFormField(
                  controller: _nameController,
                  decoration: const InputDecoration(labelText: 'Nombre'),
                  validator: _required,
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _descriptionController,
                  decoration: const InputDecoration(labelText: 'Descripción'),
                  maxLines: 2,
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: _categoryId,
                  decoration: const InputDecoration(labelText: 'Categoría'),
                  items: [
                    for (final category in widget.categories)
                      DropdownMenuItem(
                        value: category.id,
                        child: Text(category.nombre),
                      ),
                  ],
                  onChanged: (value) => setState(() => _categoryId = value),
                  validator: (value) =>
                      value == null ? 'Elegí una categoría' : null,
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _priceController,
                        decoration: const InputDecoration(labelText: 'Precio'),
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        validator: _positiveNumber,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextFormField(
                        controller: _minimumStockController,
                        decoration: const InputDecoration(
                          labelText: 'Stock mínimo',
                        ),
                        keyboardType: TextInputType.number,
                        validator: _integerNumber,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _availableStockController,
                  decoration: const InputDecoration(
                    labelText: 'Stock disponible',
                  ),
                  keyboardType: TextInputType.number,
                  validator: _availableStockNumber,
                ),
                SwitchListTile(
                  title: const Text('Producto activo'),
                  value: _active,
                  contentPadding: EdgeInsets.zero,
                  onChanged: (value) => setState(() => _active = value),
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _save,
          child: Text(editing ? 'Guardar cambios' : 'Crear'),
        ),
      ],
    );
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final id =
        widget.product?.id ??
        'producto-${DateTime.now().microsecondsSinceEpoch}';
    final product = Producto(
      id: id,
      nombre: _nameController.text.trim(),
      descripcion: _descriptionController.text.trim().isEmpty
          ? null
          : _descriptionController.text.trim(),
      precio: double.parse(_priceController.text.replaceAll(',', '.')),
      categoriaId: _categoryId!,
      stockMinimo: int.parse(_minimumStockController.text),
      activo: _active,
    );
    await getIt<ProductoRepository>().guardar(product);
    await getIt<StockRepository>().guardar(
      Stock(
        id: widget.stock?.id ?? 'stock-$id',
        productoId: id,
        cantidadDisponible: int.parse(_availableStockController.text),
        cantidadReservada: widget.stock?.cantidadReservada ?? 0,
        ultimaActualizacion: DateTime.now(),
      ),
    );
    if (mounted) Navigator.pop(context, true);
  }

  String? _required(String? value) =>
      value == null || value.trim().isEmpty ? 'Campo obligatorio' : null;

  String? _positiveNumber(String? value) =>
      value == null ||
          double.tryParse(value.replaceAll(',', '.')) == null ||
          double.parse(value.replaceAll(',', '.')) < 0
      ? 'Ingresá un número válido'
      : null;

  String? _integerNumber(String? value) =>
      value == null || int.tryParse(value) == null || int.parse(value) < 0
      ? 'Ingresá un entero válido'
      : null;

  String? _availableStockNumber(String? value) {
    final quantity = int.tryParse(value ?? '');
    if (quantity == null || quantity < 0) return 'Ingresá un entero válido';
    if (quantity < (widget.stock?.cantidadReservada ?? 0)) {
      return 'No puede ser menor al stock reservado';
    }
    return null;
  }
}
