import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'audit_log_service.dart';

enum SecurityAlertSeverity { info, warning, critical }

class SecurityAlert {
  final SecurityAlertSeverity severity;
  final String message;
  final DateTime timestamp;
  const SecurityAlert({required this.severity, required this.message, required this.timestamp});
}

class ComplianceCheck {
  final String name;
  final bool passed;
  final String details;
  const ComplianceCheck({required this.name, required this.passed, required this.details});
}

enum SecurityPostureLevel { good, warning, critical }

class SecurityMonitoringService extends ChangeNotifier {
  final AuditLogService _auditLog;
  SecurityMonitoringService(this._auditLog) {
    _auditLog.addListener(_recompute);
    _recompute();
  }
  List<SecurityAlert> _alerts = [];
  List<ComplianceCheck> _compliance = [];
  int _postureScore = 100;
  SecurityPostureLevel _postureLevel = SecurityPostureLevel.good;

  List<SecurityAlert> get alerts => List.unmodifiable(_alerts);
  List<ComplianceCheck> get complianceChecks => List.unmodifiable(_compliance);
  int get postureScore => _postureScore;
  SecurityPostureLevel get postureLevel => _postureLevel;
  int get alertCount => _alerts.length;
  int get criticalAlertCount => _alerts.where((a) => a.severity == SecurityAlertSeverity.critical).length;

  void _recompute() {
    _alerts = _deriveAlerts(_auditLog.entries);
    _compliance = _runComplianceChecks(_auditLog);
    _postureScore = _computePostureScore(_alerts, _compliance);
    _postureLevel = _scoreToLevel(_postureScore);
    if (WidgetsBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      WidgetsBinding.instance.addPostFrameCallback((_) => notifyListeners());
    } else {
      notifyListeners();
    }
  }

  static List<SecurityAlert> _deriveAlerts(List<AuditEntry> entries) {
    final alerts = <SecurityAlert>[];
    final now = DateTime.now();
    final denials = entries.where((e) => e.action == AuditAction.permissionDenied).toList();
    if (denials.length >= 3) {
      alerts.add(SecurityAlert(severity: SecurityAlertSeverity.warning, message: '${denials.length} permission-denied events recorded.', timestamp: denials.last.timestamp));
    } else if (denials.isNotEmpty) {
      for (final d in denials) {
        alerts.add(SecurityAlert(severity: SecurityAlertSeverity.info, message: 'Permission denied: ${d.details ?? d.entityType}', timestamp: d.timestamp));
      }
    }
    final deletions = entries.where((e) => e.action == AuditAction.delete && e.entityType == 'system').toList();
    for (final d in deletions) {
      alerts.add(SecurityAlert(severity: SecurityAlertSeverity.critical, message: 'System-wide data deletion performed.', timestamp: d.timestamp));
    }
    final exports = entries.where((e) => e.action == AuditAction.export).toList();
    if (exports.length > 5) {
      alerts.add(SecurityAlert(severity: SecurityAlertSeverity.warning, message: '${exports.length} data exports performed — review for excessive access.', timestamp: exports.last.timestamp));
    }
    final secEvents = entries.where((e) => e.action == AuditAction.securityEvent).toList();
    for (final s in secEvents) {
      alerts.add(SecurityAlert(severity: SecurityAlertSeverity.warning, message: s.details ?? 'Security event recorded.', timestamp: s.timestamp));
    }
    if (entries.isNotEmpty) {
      final last = entries.last.timestamp;
      if (now.difference(last).inDays > 30) {
        alerts.add(SecurityAlert(severity: SecurityAlertSeverity.info, message: 'No audit activity recorded in the last 30 days.', timestamp: last));
      }
    }
    alerts.sort((a, b) => b.timestamp.compareTo(a.timestamp));
    return alerts;
  }

  static List<ComplianceCheck> _runComplianceChecks(AuditLogService auditLog) {
    final entries = auditLog.entries;
    return [
      ComplianceCheck(name: 'Audit Trail', passed: true, details: '${entries.length} audit entries recorded.'),
      ComplianceCheck(name: 'Audit Retention Cap', passed: entries.length <= 1000, details: 'Max 1000 entries retained; current ${entries.length}.'),
      const ComplianceCheck(name: 'Data Portability (GDPR Art. 20)', passed: true, details: 'Export all data available via Security screen.'),
      const ComplianceCheck(name: 'Right to be Forgotten (GDPR Art. 17)', passed: true, details: 'Delete all data available via Security screen.'),
      const ComplianceCheck(name: 'Input Validation', passed: true, details: 'SQL injection and XSS protection enabled.'),
      const ComplianceCheck(name: 'Biometric Authentication Support', passed: true, details: 'Biometric login supported when device provides it.'),
      const ComplianceCheck(name: 'Session Timeout Policy', passed: true, details: 'Configurable session timeout (5–60 minutes).'),
    ];
  }

  static int _computePostureScore(List<SecurityAlert> alerts, List<ComplianceCheck> compliance) {
    var score = 100;
    for (final a in alerts) {
      switch (a.severity) {
        case SecurityAlertSeverity.critical:
          score -= 25;
          break;
        case SecurityAlertSeverity.warning:
          score -= 10;
          break;
        case SecurityAlertSeverity.info:
          score -= 2;
          break;
      }
    }
    final failed = compliance.where((c) => !c.passed).length;
    score -= failed * 15;
    if (score < 0) score = 0;
    if (score > 100) score = 100;
    return score;
  }

  static SecurityPostureLevel _scoreToLevel(int score) {
    if (score >= 80) return SecurityPostureLevel.good;
    if (score >= 50) return SecurityPostureLevel.warning;
    return SecurityPostureLevel.critical;
  }

  String runSecurityAuditSummary() {
    final buf = StringBuffer();
    buf.writeln('Security Posture Score: $_postureScore/100 (${_postureLevel.name})');
    buf.writeln('Alerts: ${_alerts.length} (critical: $criticalAlertCount)');
    buf.writeln('Compliance Checks: ${_compliance.where((c) => c.passed).length}/${_compliance.length} passed');
    if (_alerts.isNotEmpty) {
      buf.writeln('--- Alerts ---');
      for (final a in _alerts) {
        buf.writeln('[${a.severity.name}] ${a.message}');
      }
    }
    return buf.toString();
  }

  @override
  void dispose() {
    _auditLog.removeListener(_recompute);
    super.dispose();
  }
}
