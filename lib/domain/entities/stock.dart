class Stock {
  const Stock({
    required this.id,
    required this.productoId,
    required this.cantidadDisponible,
    this.cantidadReservada = 0,
    this.ultimaActualizacion,
  });

  final String id;
  final String productoId;
  final int cantidadDisponible;
  final int cantidadReservada;
  final DateTime? ultimaActualizacion;

  int get cantidadRealmenteDisponible => cantidadDisponible - cantidadReservada;
}
