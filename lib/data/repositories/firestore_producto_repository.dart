import 'package:cloud_firestore/cloud_firestore.dart';

import '../../domain/entities.dart';
import '../../domain/repositories.dart';
import 'firestore_helpers.dart';

class FirestoreProductoRepository implements ProductoRepository {
  FirestoreProductoRepository([FirebaseFirestore? firestore])
    : _col = (firestore ?? FirebaseFirestore.instance).collection('productos');

  final CollectionReference<Map<String, dynamic>> _col;

  Producto _desdeDoc(Doc doc) {
    final d = doc.data()!;
    return Producto(
      id: doc.id,
      nombre: d['nombre'] as String? ?? '',
      descripcion: d['descripcion'] as String?,
      precio: aDouble(d['precio']),
      categoriaId: d['categoriaId'] as String? ?? '',
      stockMinimo: aInt(d['stockMinimo']),
      activo: d['activo'] as bool? ?? true,
    );
  }

  Map<String, dynamic> _aMapa(Producto p) => {
    'nombre': p.nombre,
    'descripcion': p.descripcion,
    'precio': p.precio,
    'categoriaId': p.categoriaId,
    'stockMinimo': p.stockMinimo,
    'activo': p.activo,
  };

  @override
  Future<Producto?> obtenerPorId(String id) async {
    final doc = await _col.doc(id).get();
    return doc.exists ? _desdeDoc(doc) : null;
  }

  @override
  Future<List<Producto>> obtenerTodos() async {
    final snapshot = await _col.get();
    return snapshot.docs.map(_desdeDoc).toList()
      ..sort((a, b) => compararTexto(a.nombre, b.nombre));
  }

  @override
  Future<List<Producto>> obtenerPorCategoria(String categoriaId) async {
    final snapshot = await _col
        .where('categoriaId', isEqualTo: categoriaId)
        .get();
    return snapshot.docs.map(_desdeDoc).toList()
      ..sort((a, b) => compararTexto(a.nombre, b.nombre));
  }

  @override
  Future<Producto> guardar(Producto producto) async {
    await _col.doc(producto.id).set(_aMapa(producto));
    return producto;
  }

  @override
  Future<void> eliminar(String id) => _col.doc(id).delete();
}
