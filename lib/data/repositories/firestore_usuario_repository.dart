import 'package:cloud_firestore/cloud_firestore.dart';

import '../../domain/entities.dart';
import '../../domain/repositories.dart';
import 'firestore_helpers.dart';

class FirestoreUsuarioRepository implements UsuarioRepository {
  FirestoreUsuarioRepository([FirebaseFirestore? firestore])
    : _col = (firestore ?? FirebaseFirestore.instance).collection('usuarios');

  final CollectionReference<Map<String, dynamic>> _col;

  Usuario _desdeDoc(Doc doc) {
    final d = doc.data()!;
    return Usuario(
      id: doc.id,
      nombre: d['nombre'] as String? ?? '',
      email: d['email'] as String? ?? '',
      authUid: d['authUid'] as String?,
      rol: enumDesdeNombre(RolUsuario.values, d['rol'], RolUsuario.vendedor),
      activo: d['activo'] as bool? ?? true,
    );
  }

  Map<String, dynamic> _aMapa(Usuario u) => {
    'nombre': u.nombre,
    'email': u.email,
    'emailNormalizado': normalizarEmail(u.email),
    'authUid': u.authUid,
    'rol': u.rol.name,
    'activo': u.activo,
  };

  @override
  Future<Usuario?> obtenerPorId(String id) async {
    final doc = await _col.doc(id).get();
    return doc.exists ? _desdeDoc(doc) : null;
  }

  @override
  Future<Usuario?> obtenerPorEmail(String email) async {
    final snapshot = await _col
        .where('emailNormalizado', isEqualTo: normalizarEmail(email))
        .limit(1)
        .get();
    return snapshot.docs.isEmpty ? null : _desdeDoc(snapshot.docs.first);
  }

  @override
  Future<Usuario?> obtenerPorAuthUid(String authUid) async {
    final snapshot = await _col
        .where('authUid', isEqualTo: authUid)
        .limit(1)
        .get();
    return snapshot.docs.isEmpty ? null : _desdeDoc(snapshot.docs.first);
  }

  @override
  Future<List<Usuario>> obtenerTodos() async {
    final snapshot = await _col.get();
    return snapshot.docs.map(_desdeDoc).toList()
      ..sort((a, b) => compararTexto(a.nombre, b.nombre));
  }

  @override
  Future<Usuario> guardar(Usuario usuario) async {
    await _col.doc(usuario.id).set(_aMapa(usuario));
    return usuario;
  }

  @override
  Future<void> eliminar(String id) => _col.doc(id).delete();
}
