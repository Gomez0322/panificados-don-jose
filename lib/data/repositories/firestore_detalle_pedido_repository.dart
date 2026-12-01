import 'package:cloud_firestore/cloud_firestore.dart';

import '../../domain/entities.dart';
import '../../domain/repositories.dart';
import 'firestore_helpers.dart';

class FirestoreDetallePedidoRepository implements DetallePedidoRepository {
  FirestoreDetallePedidoRepository([FirebaseFirestore? firestore])
    : _col = (firestore ?? FirebaseFirestore.instance).collection(
        'detalles_pedido',
      );

  final CollectionReference<Map<String, dynamic>> _col;

  DetallePedido _desdeDoc(Doc doc) {
    final d = doc.data()!;
    return DetallePedido(
      id: doc.id,
      clienteId: d['clienteId'] as String? ?? '',
      fecha: aFecha(d['fecha']) ?? DateTime.now(),
      pedidoId: d['pedidoId'] as String? ?? '',
      productoId: d['productoId'] as String? ?? '',
      cantidad: aInt(d['cantidad']),
      precioUnitario: aDouble(d['precioUnitario']),
      estado: enumDesdeNombre(
        EstadoPedido.values,
        d['estado'],
        EstadoPedido.pendiente,
      ),
      total: aDouble(d['total']),
      direccionId: d['direccionId'] as String?,
      metodoPagoId: d['metodoPagoId'] as String?,
    );
  }

  Map<String, dynamic> _aMapa(DetallePedido p) => {
    'clienteId': p.clienteId,
    'fecha': aTimestamp(p.fecha),
    'pedidoId': p.pedidoId,
    'productoId': p.productoId,
    'cantidad': p.cantidad,
    'precioUnitario': p.precioUnitario,
    'estado': p.estado.name,
    'total': p.total,
    'direccionId': p.direccionId,
    'metodoPagoId': p.metodoPagoId,
  };

  @override
  Future<DetallePedido?> obtenerPorId(String id) async {
    final doc = await _col.doc(id).get();
    return doc.exists ? _desdeDoc(doc) : null;
  }

  @override
  Future<List<DetallePedido>> obtenerPorPedido(String pedidoId) async {
    final snapshot = await _col.where('pedidoId', isEqualTo: pedidoId).get();
    return snapshot.docs.map(_desdeDoc).toList()
      ..sort((a, b) => a.id.compareTo(b.id));
  }

  @override
  Future<List<DetallePedido>> obtenerPorPedidoYCliente(
    String pedidoId,
    String clienteId,
  ) async {
    final snapshot = await _col
        .where('pedidoId', isEqualTo: pedidoId)
        .where('clienteId', isEqualTo: clienteId)
        .get();
    return snapshot.docs.map(_desdeDoc).toList()
      ..sort((a, b) => a.id.compareTo(b.id));
  }

  @override
  Future<List<DetallePedido>> obtenerPorProducto(String productoId) async {
    final snapshot = await _col
        .where('productoId', isEqualTo: productoId)
        .get();
    return snapshot.docs.map(_desdeDoc).toList();
  }

  @override
  Future<DetallePedido> guardar(DetallePedido detalle) async {
    await _col.doc(detalle.id).set(_aMapa(detalle));
    return detalle;
  }

  @override
  Future<void> eliminar(String id) => _col.doc(id).delete();
}
