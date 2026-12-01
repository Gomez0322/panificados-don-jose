class Categoria {
  const Categoria({
    required this.id,
    required this.nombre,
    this.descripcion,
    this.activa = true,
  });

  final String id;
  final String nombre;
  final String? descripcion;
  final bool activa;
}
