enum EstadoEntrega { pendiente, enCamino, entregada, fallida }

class DireccionSnapshot {
  const DireccionSnapshot({
    required this.calle,
    required this.ciudad,
    this.numero,
    this.provincia,
    this.codigoPostal,
    this.referencia,
  });

  final String calle;
  final String ciudad;
  final String? numero;
  final String? provincia;
  final String? codigoPostal;
  final String? referencia;

  Map<String, String?> toMap() => {
    'calle': calle,
    'numero': numero,
    'ciudad': ciudad,
    'provincia': provincia,
    'codigoPostal': codigoPostal,
    'referencia': referencia,
  };
}

class Entrega {
  const Entrega({
    required this.id,
    required this.pedidoId,
    required this.direccionId,
    this.direccionSnapshot,
    this.estado = EstadoEntrega.pendiente,
    this.fechaEstimada,
    this.fechaEntrega,
    this.repartidorId,
  });

  final String id;
  final String pedidoId;
  final String direccionId;
  final DireccionSnapshot? direccionSnapshot;
  final EstadoEntrega estado;
  final DateTime? fechaEstimada;
  final DateTime? fechaEntrega;
  final String? repartidorId;
}
