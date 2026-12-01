import 'package:cloud_firestore/cloud_firestore.dart';

import '../../domain/entities.dart';
import '../../domain/repositories.dart';
import 'firestore_helpers.dart';

class FirestoreDireccionRepository implements DireccionRepository {
  FirestoreDireccionRepository([FirebaseFirestore? firestore])
    : _col = (firestore ?? FirebaseFirestore.instance).collection(
        'direcciones',
      );

  final CollectionReference<Map<String, dynamic>> _col;

  Direccion _desdeDoc(Doc doc) {
    final d = doc.data()!;
    return Direccion(
      id: doc.id,
      clienteId: d['clienteId'] as String? ?? '',
      calle: d['calle'] as String? ?? '',
      ciudad: d['ciudad'] as String? ?? '',
      numero: d['numero'] as String?,
      provincia: d['provincia'] as String?,
      codigoPostal: d['codigoPostal'] as String?,
      referencia: d['referencia'] as String?,
      principal: d['principal'] as bool? ?? false,
    );
  }

  Map<String, dynamic> _aMapa(Direccion d) => {
    'clienteId': d.clienteId,
    'calle': d.calle,
    'ciudad': d.ciudad,
    'numero': d.numero,
    'provincia': d.provincia,
    'codigoPostal': d.codigoPostal,
    'referencia': d.referencia,
    'principal': d.principal,
  };

  @override
  Future<Direccion?> obtenerPorId(String id) async {
    final doc = await _col.doc(id).get();
    return doc.exists ? _desdeDoc(doc) : null;
  }

  @override
  Future<List<Direccion>> obtenerPorCliente(String clienteId) async {
    final snapshot = await _col.where('clienteId', isEqualTo: clienteId).get();
    return snapshot.docs.map(_desdeDoc).toList();
  }

  @override
  Future<Direccion?> obtenerPrincipalPorCliente(String clienteId) async {
    final snapshot = await _col
        .where('clienteId', isEqualTo: clienteId)
        .where('principal', isEqualTo: true)
        .limit(1)
        .get();
    return snapshot.docs.isEmpty ? null : _desdeDoc(snapshot.docs.first);
  }

  @override
  Future<Direccion> guardar(Direccion direccion) async {
    await _col.doc(direccion.id).set(_aMapa(direccion));
    return direccion;
  }

  @override
  Future<void> eliminar(String id) => _col.doc(id).delete();
}
