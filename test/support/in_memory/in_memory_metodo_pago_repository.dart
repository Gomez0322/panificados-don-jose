import 'package:don_jose/domain/entities.dart';
import 'package:don_jose/domain/repositories.dart';

class InMemoryMetodoPagoRepository implements MetodoPagoRepository {
  static const _methods = [
    MetodoPago(
      id: 'efectivo',
      nombre: 'Efectivo',
      tipo: TipoMetodoPago.efectivo,
    ),
  ];

  @override
  Future<MetodoPago?> obtenerPorId(String id) async {
    for (final method in _methods) {
      if (method.id == id) return method;
    }
    return null;
  }

  @override
  Future<List<MetodoPago>> obtenerTodos() async => _methods;

  @override
  Future<List<MetodoPago>> obtenerActivos() async =>
      _methods.where((method) => method.activo).toList();

  @override
  Future<MetodoPago> guardar(MetodoPago metodoPago) async => metodoPago;

  @override
  Future<void> eliminar(String id) async {}
}
