import 'package:cloud_firestore/cloud_firestore.dart';

import '../../domain/entities.dart';
import '../../domain/repositories.dart';
import 'firestore_helpers.dart';

class FirestoreCategoriaRepository implements CategoriaRepository {
  FirestoreCategoriaRepository([FirebaseFirestore? firestore])
    : _col = (firestore ?? FirebaseFirestore.instance).collection('categorias');

  final CollectionReference<Map<String, dynamic>> _col;

  Categoria _desdeDoc(Doc doc) {
    final d = doc.data()!;
    return Categoria(
      id: doc.id,
      nombre: d['nombre'] as String? ?? '',
      descripcion: d['descripcion'] as String?,
      activa: d['activa'] as bool? ?? true,
    );
  }

  Map<String, dynamic> _aMapa(Categoria c) => {
    'nombre': c.nombre,
    'descripcion': c.descripcion,
    'activa': c.activa,
  };

  @override
  Future<Categoria?> obtenerPorId(String id) async {
    final doc = await _col.doc(id).get();
    return doc.exists ? _desdeDoc(doc) : null;
  }

  @override
  Future<List<Categoria>> obtenerTodas() async {
    final snapshot = await _col.get();
    return snapshot.docs.map(_desdeDoc).toList()
      ..sort((a, b) => compararTexto(a.nombre, b.nombre));
  }

  @override
  Future<Categoria> guardar(Categoria categoria) async {
    await _col.doc(categoria.id).set(_aMapa(categoria));
    return categoria;
  }

  @override
  Future<void> eliminar(String id) => _col.doc(id).delete();
}
