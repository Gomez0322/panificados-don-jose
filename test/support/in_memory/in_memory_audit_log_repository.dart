import 'package:don_jose/domain/entities.dart';
import 'package:don_jose/domain/repositories/audit_log_repository.dart';

class InMemoryAuditLogRepository implements AuditLogRepository {
  final List<AuditEvent> events = [];

  @override
  Stream<List<AuditEvent>> observarUltimos({int limite = 20}) =>
      Stream.value(events.take(limite).toList());
}
