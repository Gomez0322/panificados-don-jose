import 'package:cloud_firestore/cloud_firestore.dart';

import '../../domain/entities.dart';
import '../../domain/repositories.dart';
import 'firestore_helpers.dart';

class FirestoreStockRepository implements StockRepository {
  FirestoreStockRepository([FirebaseFirestore? firestore])
    : _col = (firestore ?? FirebaseFirestore.instance).collection('stock');

  final CollectionReference<Map<String, dynamic>> _col;

  Stock _desdeDoc(Doc doc) {
    final d = doc.data()!;
    return Stock(
      id: doc.id,
      productoId: d['productoId'] as String? ?? '',
      cantidadDisponible: aInt(d['cantidadDisponible']),
      cantidadReservada: aInt(d['cantidadReservada']),
      ultimaActualizacion: aFecha(d['ultimaActualizacion']),
    );
  }

  Map<String, dynamic> _aMapa(Stock s) => {
    'productoId': s.productoId,
    'cantidadDisponible': s.cantidadDisponible,
    'cantidadReservada': s.cantidadReservada,
    'ultimaActualizacion': aTimestamp(s.ultimaActualizacion),
  };

  @override
  Future<Stock?> obtenerPorId(String id) async {
    final doc = await _col.doc(id).get();
    return doc.exists ? _desdeDoc(doc) : null;
  }

  @override
  Future<Stock?> obtenerPorProducto(String productoId) async {
    final snapshot = await _col
        .where('productoId', isEqualTo: productoId)
        .limit(1)
        .get();
    return snapshot.docs.isEmpty ? null : _desdeDoc(snapshot.docs.first);
  }

  @override
  Future<List<Stock>> obtenerTodos() async {
    final snapshot = await _col.get();
    return snapshot.docs.map(_desdeDoc).toList();
  }

  @override
  Future<Stock> guardar(Stock stock) async {
    await _col.doc(stock.id).set(_aMapa(stock));
    return stock;
  }

  @override
  Future<void> eliminar(String id) => _col.doc(id).delete();
}
