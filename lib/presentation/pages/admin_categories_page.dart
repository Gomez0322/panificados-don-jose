import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:don_jose/presentation/widgets/bakery_loading_indicator.dart';

import '../../app/di/service_locator.dart';
import '../../domain/entities.dart';
import '../../domain/repositories.dart';

class AdminCategoriesPage extends StatefulWidget {
  const AdminCategoriesPage({super.key});

  @override
  State<AdminCategoriesPage> createState() => _AdminCategoriesPageState();
}

class _AdminCategoriesPageState extends State<AdminCategoriesPage> {
  late Future<List<Categoria>> _categoriesFuture;

  @override
  void initState() {
    super.initState();
    _categoriesFuture = _loadCategories();
  }

  Future<List<Categoria>> _loadCategories() =>
      getIt<CategoriaRepository>().obtenerTodas();

  void _refresh() => setState(() => _categoriesFuture = _loadCategories());

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF9F5EF),
      appBar: AppBar(
        title: const Text('Gestionar categorías'),
        leading: IconButton(
          onPressed: () => context.go('/admin'),
          icon: const Icon(Icons.arrow_back),
        ),
        actions: [
          IconButton(
            onPressed: () => _openCategoryForm(),
            tooltip: 'Crear categoría',
            icon: const Icon(Icons.create_new_folder_outlined),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openCategoryForm(),
        backgroundColor: const Color(0xFFB9573F),
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('Crear categoría'),
      ),
      body: FutureBuilder<List<Categoria>>(
        future: _categoriesFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: BakeryLoadingIndicator());
          }
          if (snapshot.hasError || !snapshot.hasData) {
            return const Center(
              child: Text('No pudimos cargar las categorías.'),
            );
          }
          final categories = snapshot.data!;
          if (categories.isEmpty) return _buildEmptyState();
          return _buildCategories(categories);
        },
      ),
    );
  }

  Widget _buildCategories(List<Categoria> categories) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 100),
      children: [
        const Text(
          'Categorías',
          style: TextStyle(
            color: Color(0xFF30251F),
            fontSize: 27,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Organizá el catálogo para que tus clientes encuentren todo más fácil.',
          style: TextStyle(color: Color(0xFF87766A)),
        ),
        const SizedBox(height: 20),
        ...categories.map(
          (category) => _CategoryCard(
            category: category,
            onEdit: () => _openCategoryForm(category: category),
            onDelete: () => _deleteCategory(category),
          ),
        ),
      ],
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
              Icons.category_outlined,
              color: Color(0xFFB9573F),
              size: 56,
            ),
            const SizedBox(height: 16),
            const Text(
              'Todavía no hay categorías',
              style: TextStyle(
                color: Color(0xFF30251F),
                fontSize: 19,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: () => _openCategoryForm(),
              child: const Text('Crear categoría'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openCategoryForm({Categoria? category}) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => _CategoryFormDialog(category: category),
    );
    if (saved == true && mounted) _refresh();
  }

  Future<void> _deleteCategory(Categoria category) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Eliminar categoría'),
        content: Text('¿Querés eliminar la categoría ${category.nombre}?'),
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
    await getIt<CategoriaRepository>().eliminar(category.id);
    if (mounted) {
      _refresh();
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Categoría eliminada')));
    }
  }
}

class _CategoryCard extends StatelessWidget {
  const _CategoryCard({
    required this.category,
    required this.onEdit,
    required this.onDelete,
  });

  final Categoria category;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final statusColor = category.activa
        ? const Color(0xFF3A8D68)
        : const Color(0xFF87766A);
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
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: const Color(0xFFF6E4D7),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(
              Icons.category_outlined,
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
                  category.nombre,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFF30251F),
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  category.descripcion?.isNotEmpty == true
                      ? category.descripcion!
                      : 'Sin descripción',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFF87766A),
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 7),
                Text(
                  category.activa ? 'Activa' : 'Inactiva',
                  style: TextStyle(
                    color: statusColor,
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
                tooltip: 'Editar categoría',
                icon: const Icon(Icons.edit_outlined),
              ),
              IconButton(
                onPressed: onDelete,
                tooltip: 'Eliminar categoría',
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

class _CategoryFormDialog extends StatefulWidget {
  const _CategoryFormDialog({this.category});

  final Categoria? category;

  @override
  State<_CategoryFormDialog> createState() => _CategoryFormDialogState();
}

class _CategoryFormDialogState extends State<_CategoryFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _descriptionController;
  late bool _active;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.category?.nombre);
    _descriptionController = TextEditingController(
      text: widget.category?.descripcion,
    );
    _active = widget.category?.activa ?? true;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.category != null;
    return AlertDialog(
      title: Text(editing ? 'Editar categoría' : 'Crear categoría'),
      content: SizedBox(
        width: 420,
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _nameController,
                decoration: const InputDecoration(
                  labelText: 'Nombre',
                  prefixIcon: Icon(Icons.label_outline),
                ),
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Ingresá un nombre'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _descriptionController,
                decoration: const InputDecoration(
                  labelText: 'Descripción',
                  prefixIcon: Icon(Icons.notes_outlined),
                ),
                maxLines: 3,
              ),
              SwitchListTile(
                title: const Text('Categoría activa'),
                value: _active,
                contentPadding: EdgeInsets.zero,
                onChanged: (value) => setState(() => _active = value),
              ),
            ],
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
        widget.category?.id ??
        'categoria-${DateTime.now().microsecondsSinceEpoch}';
    await getIt<CategoriaRepository>().guardar(
      Categoria(
        id: id,
        nombre: _nameController.text.trim(),
        descripcion: _descriptionController.text.trim().isEmpty
            ? null
            : _descriptionController.text.trim(),
        activa: _active,
      ),
    );
    if (mounted) Navigator.pop(context, true);
  }
}
