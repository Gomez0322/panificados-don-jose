class Producto {
  const Producto({
    required this.id,
    required this.nombre,
    required this.precio,
    required this.categoriaId,
    this.descripcion,
    this.stockMinimo = 0,
    this.activo = true,
  });

  final String id;
  final String nombre;
  final String? descripcion;
  final double precio;
  final String categoriaId;
  final int stockMinimo;
  final bool activo;
}
