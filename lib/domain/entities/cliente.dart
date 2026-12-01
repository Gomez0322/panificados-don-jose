class Cliente {
  const Cliente({
    required this.id,
    required this.nombre,
    this.apellido = '',
    required this.email,
    this.authUid,
    this.telefono,
    this.documento,
    this.activo = true,
  });

  final String id;
  final String nombre;
  final String apellido;
  final String email;
  final String? authUid;
  final String? telefono;
  final String? documento;
  final bool activo;
}
