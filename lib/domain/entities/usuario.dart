enum RolUsuario { administrador, vendedor, repartidor }

class Usuario {
  const Usuario({
    required this.id,
    required this.nombre,
    required this.email,
    this.authUid,
    this.rol = RolUsuario.vendedor,
    this.activo = true,
  });

  final String id;
  final String nombre;
  final String email;
  final String? authUid;
  final RolUsuario rol;
  final bool activo;
}
