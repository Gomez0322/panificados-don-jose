import 'package:cloud_firestore/cloud_firestore.dart';

import '../../domain/entities.dart';
import '../../domain/repositories.dart';
import 'firestore_helpers.dart';

class FirestoreClienteRepository implements ClienteRepository {
  FirestoreClienteRepository([FirebaseFirestore? firestore])
    : _col = (firestore ?? FirebaseFirestore.instance).collection('clientes');

  final CollectionReference<Map<String, dynamic>> _col;

  Cliente _desdeDoc(Doc doc) {
    final d = doc.data()!;
    return Cliente(
      id: doc.id,
      nombre: d['nombre'] as String? ?? '',
      apellido: d['apellido'] as String? ?? '',
      email: d['email'] as String? ?? '',
      authUid: d['authUid'] as String?,
      telefono: d['telefono'] as String?,
      documento: d['documento'] as String?,
      activo: d['activo'] as bool? ?? true,
    );
  }

  Map<String, dynamic> _aMapa(Cliente c) => {
    'nombre': c.nombre,
    'apellido': c.apellido,
    'email': c.email,
    'emailNormalizado': normalizarEmail(c.email),
    'authUid': c.authUid,
    'telefono': c.telefono,
    'documento': c.documento,
    'activo': c.activo,
  };

  @override
  Future<Cliente?> obtenerPorId(String id) async {
    final doc = await _col.doc(id).get();
    return doc.exists ? _desdeDoc(doc) : null;
  }

  @override
  Future<Cliente?> obtenerPorEmail(String email) async {
    final snapshot = await _col
        .where('emailNormalizado', isEqualTo: normalizarEmail(email))
        .limit(1)
        .get();
    return snapshot.docs.isEmpty ? null : _desdeDoc(snapshot.docs.first);
  }

  @override
  Future<Cliente?> obtenerPorAuthUid(String authUid) async {
    final snapshot = await _col
        .where('authUid', isEqualTo: authUid)
        .limit(1)
        .get();
    return snapshot.docs.isEmpty ? null : _desdeDoc(snapshot.docs.first);
  }

  @override
  Future<List<Cliente>> obtenerTodos() async {
    final snapshot = await _col.get();
    return snapshot.docs.map(_desdeDoc).toList()
      ..sort((a, b) => compararTexto(a.nombre, b.nombre));
  }

  @override
  Future<Cliente> guardar(Cliente cliente) async {
    await _col.doc(cliente.id).set(_aMapa(cliente));
    return cliente;
  }

  @override
  Future<void> eliminar(String id) => _col.doc(id).delete();
}
