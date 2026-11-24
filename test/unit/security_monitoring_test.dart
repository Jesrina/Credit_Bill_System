import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_application_1/services/audit_log_service.dart';
import 'package:flutter_application_1/services/security_monitoring_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('SecurityMonitoringService', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test('starts with no alerts and full posture score when audit log empty', () async {
      final audit = AuditLogService();
      await Future.delayed(const Duration(milliseconds: 50));
      final monitoring = SecurityMonitoringService(audit);
      expect(monitoring.alerts, isEmpty);
      expect(monitoring.postureScore, 100);
      expect(monitoring.postureLevel, SecurityPostureLevel.good);
      expect(monitoring.complianceChecks, isNotEmpty);
      monitoring.dispose();
      audit.dispose();
    });

    test('generates critical alert on system data deletion', () async {
      final audit = AuditLogService();
      await Future.delayed(const Duration(milliseconds: 50));
      await audit.log(action: AuditAction.delete, entityType: 'system', details: 'All data deleted');
      await Future.delayed(const Duration(milliseconds: 50));
      final monitoring = SecurityMonitoringService(audit);
      expect(monitoring.criticalAlertCount, greaterThanOrEqualTo(1));
      expect(monitoring.postureScore, lessThan(100));
      monitoring.dispose();
      audit.dispose();
    });

    test('generates warning alert on 3+ permission denials', () async {
      final audit = AuditLogService();
      await Future.delayed(const Duration(milliseconds: 50));
      for (var i = 0; i < 3; i++) {
        await audit.log(action: AuditAction.permissionDenied, entityType: 'user', details: 'denied $i');
      }
      await Future.delayed(const Duration(milliseconds: 50));
      final monitoring = SecurityMonitoringService(audit);
      expect(monitoring.alerts.any((a) => a.severity == SecurityAlertSeverity.warning), isTrue);
      monitoring.dispose();
      audit.dispose();
    });

    test('runSecurityAuditSummary returns non-empty string', () async {
      final audit = AuditLogService();
      await Future.delayed(const Duration(milliseconds: 50));
      final monitoring = SecurityMonitoringService(audit);
      final summary = monitoring.runSecurityAuditSummary();
      expect(summary, contains('Security Posture Score'));
      monitoring.dispose();
      audit.dispose();
    });
  });
}
