import 'package:cloud_firestore/cloud_firestore.dart';

import '../../domain/entities.dart';
import '../../domain/repositories.dart';
import 'firestore_helpers.dart';

class FirestoreEntregaRepository implements EntregaRepository {
  FirestoreEntregaRepository([FirebaseFirestore? firestore])
    : _col = (firestore ?? FirebaseFirestore.instance).collection('entregas');

  final CollectionReference<Map<String, dynamic>> _col;

  Entrega _desdeDoc(Doc doc) {
    final d = doc.data()!;
    final snapshot = d['direccionSnapshot'];
    return Entrega(
      id: doc.id,
      pedidoId: d['pedidoId'] as String? ?? '',
      direccionId: d['direccionId'] as String? ?? '',
      direccionSnapshot: snapshot == null
          ? null
          : _addressSnapshotFrom(snapshot),
      estado: enumDesdeNombre(
        EstadoEntrega.values,
        d['estado'],
        EstadoEntrega.pendiente,
      ),
      fechaEstimada: aFecha(d['fechaEstimada']),
      fechaEntrega: aFecha(d['fechaEntrega']),
      repartidorId: d['repartidorId'] as String?,
    );
  }

  Map<String, dynamic> _aMapa(Entrega e) => {
    'pedidoId': e.pedidoId,
    'direccionId': e.direccionId,
    'direccionSnapshot': e.direccionSnapshot?.toMap(),
    'estado': e.estado.name,
    'fechaEstimada': aTimestamp(e.fechaEstimada),
    'fechaEntrega': aTimestamp(e.fechaEntrega),
    'repartidorId': e.repartidorId,
  };

  DireccionSnapshot _addressSnapshotFrom(Object? value) {
    if (value is! Map<String, dynamic>) {
      throw const FormatException('El snapshot de dirección no es válido.');
    }
    final calle = value['calle'];
    final ciudad = value['ciudad'];
    if (calle is! String ||
        calle.trim().isEmpty ||
        ciudad is! String ||
        ciudad.trim().isEmpty) {
      throw const FormatException(
        'El snapshot no contiene una dirección completa.',
      );
    }

    String? optionalString(String key) {
      final field = value[key];
      if (field == null) return null;
      if (field is String) return field;
      throw FormatException('El campo $key del snapshot no es válido.');
    }

    return DireccionSnapshot(
      calle: calle,
      numero: optionalString('numero'),
      ciudad: ciudad,
      provincia: optionalString('provincia'),
      codigoPostal: optionalString('codigoPostal'),
      referencia: optionalString('referencia'),
    );
  }

  @override
  Future<Entrega?> obtenerPorId(String id) async {
    final doc = await _col.doc(id).get();
    return doc.exists ? _desdeDoc(doc) : null;
  }

  @override
  Future<Entrega?> obtenerPorPedido(String pedidoId) async {
    final snapshot = await _col
        .where('pedidoId', isEqualTo: pedidoId)
        .limit(1)
        .get();
    return snapshot.docs.isEmpty ? null : _desdeDoc(snapshot.docs.first);
  }

  @override
  Future<List<Entrega>> obtenerPorRepartidor(String repartidorId) async {
    final snapshot = await _col
        .where('repartidorId', isEqualTo: repartidorId)
        .get();
    return snapshot.docs.map(_desdeDoc).toList();
  }

  @override
  Future<Entrega> guardar(Entrega entrega) async {
    await _col.doc(entrega.id).set(_aMapa(entrega));
    return entrega;
  }

  @override
  Future<void> eliminar(String id) => _col.doc(id).delete();
}
