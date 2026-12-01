import 'package:cloud_firestore/cloud_firestore.dart';

import '../../domain/entities.dart';
import '../../domain/repositories.dart';
import 'firestore_helpers.dart';

class FirestoreFacturaRepository implements FacturaRepository {
  FirestoreFacturaRepository([FirebaseFirestore? firestore])
    : _col = (firestore ?? FirebaseFirestore.instance).collection('facturas');

  final CollectionReference<Map<String, dynamic>> _col;

  Factura _desdeDoc(Doc doc) {
    final d = doc.data()!;
    return Factura(
      id: doc.id,
      clienteId: d['clienteId'] as String? ?? '',
      fecha: aFecha(d['fecha']) ?? DateTime.now(),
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

  Map<String, dynamic> _aMapa(Factura f) => {
    'clienteId': f.clienteId,
    'fecha': aTimestamp(f.fecha),
    'subtotal': f.subtotal,
    'impuestos': f.impuestos,
    'descuento': f.descuento,
    'total': f.total,
    'estado': f.estado.name,
    'metodoPagoId': f.metodoPagoId,
  };

  List<Factura> _ordenadas(QuerySnapshot<Map<String, dynamic>> snapshot) {
    return snapshot.docs.map(_desdeDoc).toList()
      ..sort((a, b) => a.fecha.compareTo(b.fecha));
  }

  @override
  Future<Factura?> obtenerPorId(String id) async {
    final doc = await _col.doc(id).get();
    return doc.exists ? _desdeDoc(doc) : null;
  }

  @override
  Future<List<Factura>> obtenerPorCliente(String clienteId) async {
    return _ordenadas(
      await _col.where('clienteId', isEqualTo: clienteId).get(),
    );
  }

  @override
  Future<List<Factura>> obtenerPorEstado(EstadoFactura estado) async {
    return _ordenadas(await _col.where('estado', isEqualTo: estado.name).get());
  }

  @override
  Future<Factura> guardar(Factura factura) async {
    await _col.doc(factura.id).set(_aMapa(factura));
    return factura;
  }

  @override
  Future<void> eliminar(String id) => _col.doc(id).delete();
}
