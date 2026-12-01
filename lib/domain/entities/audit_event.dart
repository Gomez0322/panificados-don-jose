class AuditEvent {
  const AuditEvent({
    required this.id,
    required this.timestamp,
    required this.actorUid,
    required this.accion,
    required this.entidadId,
    required this.detalle,
  });

  final String id;
  final DateTime timestamp;
  final String actorUid;
  final String accion;
  final String entidadId;
  final Map<String, dynamic> detalle;
}
