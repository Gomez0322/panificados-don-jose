import 'package:cloud_firestore/cloud_firestore.dart';

import '../../domain/entities.dart';
import '../../domain/repositories.dart';
import 'firestore_helpers.dart';

class FirestoreMetodoPagoRepository implements MetodoPagoRepository {
  FirestoreMetodoPagoRepository([FirebaseFirestore? firestore])
    : _col = (firestore ?? FirebaseFirestore.instance).collection(
        'metodos_pago',
      );

  final CollectionReference<Map<String, dynamic>> _col;

  MetodoPago _desdeDoc(Doc doc) {
    final d = doc.data()!;
    return MetodoPago(
      id: doc.id,
      nombre: d['nombre'] as String? ?? '',
      tipo: enumDesdeNombre(
        TipoMetodoPago.values,
        d['tipo'],
        TipoMetodoPago.otro,
      ),
      activo: d['activo'] as bool? ?? true,
    );
  }

  Map<String, dynamic> _aMapa(MetodoPago m) => {
    'nombre': m.nombre,
    'tipo': m.tipo.name,
    'activo': m.activo,
  };

  List<MetodoPago> _ordenados(QuerySnapshot<Map<String, dynamic>> snapshot) {
    return snapshot.docs.map(_desdeDoc).toList()
      ..sort((a, b) => a.tipo.index.compareTo(b.tipo.index));
  }

  @override
  Future<MetodoPago?> obtenerPorId(String id) async {
    final doc = await _col.doc(id).get();
    return doc.exists ? _desdeDoc(doc) : null;
  }

  @override
  Future<List<MetodoPago>> obtenerTodos() async => _ordenados(await _col.get());

  @override
  Future<List<MetodoPago>> obtenerActivos() async {
    return _ordenados(await _col.where('activo', isEqualTo: true).get());
  }

  @override
  Future<MetodoPago> guardar(MetodoPago metodoPago) async {
    await _col.doc(metodoPago.id).set(_aMapa(metodoPago));
    return metodoPago;
  }

  @override
  Future<void> eliminar(String id) => _col.doc(id).delete();
}
