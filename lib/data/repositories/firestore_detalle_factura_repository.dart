import 'package:cloud_firestore/cloud_firestore.dart';

import '../../domain/entities.dart';
import '../../domain/repositories.dart';
import 'firestore_helpers.dart';

class FirestoreDetalleFacturaRepository implements DetalleFacturaRepository {
  FirestoreDetalleFacturaRepository([FirebaseFirestore? firestore])
    : _col = (firestore ?? FirebaseFirestore.instance).collection(
        'detalles_factura',
      );

  final CollectionReference<Map<String, dynamic>> _col;

  DetalleFactura _desdeDoc(Doc doc) {
    final d = doc.data()!;
    return DetalleFactura(
      id: doc.id,
      clienteId: d['clienteId'] as String? ?? '',
      fecha: aFecha(d['fecha']) ?? DateTime.now(),
      facturaId: d['facturaId'] as String? ?? '',
      productoId: d['productoId'] as String? ?? '',
      cantidad: aInt(d['cantidad']),
      precioUnitario: aDouble(d['precioUnitario']),
      subtotal: aDouble(d['subtotal']),
      impuestos: aDouble(d['impuestos']),
      descuento: aDouble(d['descuento']),
      total: aDouble(d['total']),
      estado: enumDesdeNombre(
        EstadoFactura.values,
        d['estado'],
        EstadoFactura.pendiente,
      ),
      metodoPagoId: d['metodoPagoId'] as String?,
    );
  }

  Map<String, dynamic> _aMapa(DetalleFactura f) => {
    'clienteId': f.clienteId,
    'fecha': aTimestamp(f.fecha),
    'facturaId': f.facturaId,
    'productoId': f.productoId,
    'cantidad': f.cantidad,
    'precioUnitario': f.precioUnitario,
    'subtotal': f.subtotal,
    'impuestos': f.impuestos,
    'descuento': f.descuento,
    'total': f.total,
    'estado': f.estado.name,
    'metodoPagoId': f.metodoPagoId,
  };

  @override
  Future<DetalleFactura?> obtenerPorId(String id) async {
    final doc = await _col.doc(id).get();
    return doc.exists ? _desdeDoc(doc) : null;
  }

  @override
  Future<List<DetalleFactura>> obtenerPorFactura(String facturaId) async {
    final snapshot = await _col.where('facturaId', isEqualTo: facturaId).get();
    return snapshot.docs.map(_desdeDoc).toList()
      ..sort((a, b) => a.id.compareTo(b.id));
  }

  @override
  Future<List<DetalleFactura>> obtenerPorProducto(String productoId) async {
    final snapshot = await _col
        .where('productoId', isEqualTo: productoId)
        .get();
    return snapshot.docs.map(_desdeDoc).toList();
  }

  @override
  Future<DetalleFactura> guardar(DetalleFactura detalle) async {
    await _col.doc(detalle.id).set(_aMapa(detalle));
    return detalle;
  }

  @override
  Future<void> eliminar(String id) => _col.doc(id).delete();
}
