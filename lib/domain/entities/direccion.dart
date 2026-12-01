class Direccion {
  const Direccion({
    required this.id,
    required this.clienteId,
    required this.calle,
    required this.ciudad,
    this.numero,
    this.provincia,
    this.codigoPostal,
    this.referencia,
    this.principal = false,
  });

  final String id;
  final String clienteId;
  final String calle;
  final String ciudad;
  final String? numero;
  final String? provincia;
  final String? codigoPostal;
  final String? referencia;
  final bool principal;
}
