import '../entities.dart';

abstract interface class AuditLogRepository {
  Stream<List<AuditEvent>> observarUltimos({int limite = 20});
}
