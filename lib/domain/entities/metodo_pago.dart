enum TipoMetodoPago { efectivo, tarjeta, transferencia, otro }

class MetodoPago {
  const MetodoPago({
    required this.id,
    required this.nombre,
    required this.tipo,
    this.activo = true,
  });

  final String id;
  final String nombre;
  final TipoMetodoPago tipo;
  final bool activo;
}
