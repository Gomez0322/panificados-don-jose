import 'package:cloud_firestore/cloud_firestore.dart';

import '../../domain/entities.dart';
import '../../domain/repositories/audit_log_repository.dart';

class FirestoreAuditLogRepository implements AuditLogRepository {
  FirestoreAuditLogRepository([FirebaseFirestore? firestore])
    : _collection = (firestore ?? FirebaseFirestore.instance).collection(
        'auditoria',
      );

  final CollectionReference<Map<String, dynamic>> _collection;

  @override
  Stream<List<AuditEvent>> observarUltimos({int limite = 20}) {
    return _collection
        .orderBy('timestamp', descending: true)
        .limit(limite)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs.map((document) {
            final data = document.data();
            final timestamp = data['timestamp'];
            final detail = data['detalle'];
            if (timestamp is! Timestamp) {
              throw StateError(
                'El evento de auditoría ${document.id} no tiene timestamp válido.',
              );
            }
            return AuditEvent(
              id: document.id,
              timestamp: timestamp.toDate(),
              actorUid: data['actorUid'] as String? ?? 'unknown',
              accion: data['accion'] as String? ?? 'evento',
              entidadId: data['entidadId'] as String? ?? '',
              detalle: detail is Map
                  ? Map<String, dynamic>.from(detail)
                  : const {},
            );
          }).toList(),
        );
  }
}
