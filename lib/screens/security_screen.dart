import 'dart:io';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import '../services/audit_log_service.dart';
import '../services/security_monitoring_service.dart';
import '../services/secure_storage_service.dart';
import '../services/biometric_auth_service.dart';
import '../services/gdpr_compliance_service.dart';
import '../providers/customer_provider.dart';
import '../providers/invoice_provider.dart';
import '../models/payment.dart';
import 'package:provider/provider.dart';

class SecurityScreen extends StatefulWidget {
  const SecurityScreen({super.key});

  @override
  State<SecurityScreen> createState() => _SecurityScreenState();
}

class _SecurityScreenState extends State<SecurityScreen> {
  bool _biometricAvailable = false;
  bool _biometricEnabled = false;
  Duration _sessionTimeout = const Duration(minutes: 15);
  bool _isExporting = false;

  @override
  void initState() {
    super.initState();
    _checkBiometric();
    _loadSettings();
  }

  Future<void> _checkBiometric() async {
    final available = await BiometricAuthService.isAvailable();
    setState(() => _biometricAvailable = available);
  }

  Future<void> _loadSettings() async {
    final enabled = await SecureStorageService.read('biometric_enabled');
    final timeout = await SecureStorageService.read('session_timeout_minutes');
    setState(() {
      _biometricEnabled = enabled == 'true';
      if (timeout != null) {
        final mins = int.tryParse(timeout);
        if (mins != null) _sessionTimeout = Duration(minutes: mins);
      }
    });
  }

  Future<void> _toggleBiometric(bool value) async {
    if (value) {
      final success = await BiometricAuthService.authenticate(
        reason: 'Authenticate to enable biometric login',
      );
      if (!success) return;
    }
    await SecureStorageService.write('biometric_enabled', value.toString());
    setState(() => _biometricEnabled = value);
  }

  Future<void> _setSessionTimeout(int minutes) async {
    await SecureStorageService.write('session_timeout_minutes', minutes.toString());
    setState(() => _sessionTimeout = Duration(minutes: minutes));
  }

  Future<void> _exportAllData() async {
    setState(() => _isExporting = true);
    try {
      final customerProvider = context.read<CustomerProvider>();
      final invoiceProvider = context.read<InvoiceProvider>();
      final auditLog = context.read<AuditLogService>();

      final allPayments = <Payment>[];
      for (final inv in invoiceProvider.invoices) {
        allPayments.addAll(invoiceProvider.getPaymentsForInvoice(inv.id));
      }

      final data = GdprComplianceService.exportAllData(
        customers: customerProvider.allCustomers,
        invoices: invoiceProvider.invoices,
        payments: allPayments,
      );

      final path = await GdprComplianceService.saveExportToFile(
        data,
        'credit_bill_data_export_${DateTime.now().millisecondsSinceEpoch}.json',
      );

      await auditLog.log(
        action: AuditAction.export,
        entityType: 'system',
        details: 'Full data export to $path',
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Data exported to: $path'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Export failed: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auditLog = context.watch<AuditLogService>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Security & Compliance'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Security settings
            _buildSectionTitle('Security Settings'),
            const SizedBox(height: 8),
            Card(
              child: Column(
                children: [
                  SwitchListTile(
                    title: const Text('Biometric Authentication'),
                    subtitle: Text(_biometricAvailable
                        ? 'Use fingerprint or face ID to unlock'
                        : 'Not available on this device'),
                    value: _biometricEnabled,
                    onChanged: _biometricAvailable ? _toggleBiometric : null,
                    secondary: const Icon(Icons.fingerprint),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.timer),
                    title: const Text('Session Timeout'),
                    subtitle: Text('${_sessionTimeout.inMinutes} minutes'),
                    trailing: DropdownButton<int>(
                      value: _sessionTimeout.inMinutes,
                      items: [5, 10, 15, 30, 60].map((mins) {
                        return DropdownMenuItem(
                          value: mins,
                          child: Text('$mins min'),
                        );
                      }).toList(),
                      onChanged: (mins) {
                        if (mins != null) _setSessionTimeout(mins);
                      },
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // GDPR Compliance
            _buildSectionTitle('GDPR Compliance'),
            const SizedBox(height: 8),
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.download),
                    title: const Text('Export All Data'),
                    subtitle: const Text('Download all system data as JSON (Right to Portability)'),
                    trailing: _isExporting
                        ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.chevron_right),
                    onTap: _isExporting ? null : _exportAllData,
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.delete_forever, color: Colors.red),
                    title: const Text('Delete All Data'),
                    subtitle: const Text('Permanently delete all data (Right to be Forgotten)'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => _confirmDeleteAll(),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Audit Log
            _buildSectionTitle('Audit Log (${auditLog.count} entries)'),
            const SizedBox(height: 8),
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.list_alt),
                    title: const Text('View Audit Log'),
                    subtitle: const Text('View all recorded actions and security events'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => _showAuditLog(auditLog),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.file_download),
                    title: const Text('Export Audit Log'),
                    subtitle: const Text('Export audit log as JSON'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => _exportAuditLog(auditLog),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.delete, color: Colors.red),
                    title: const Text('Clear Audit Log'),
                    subtitle: const Text('Delete all audit log entries'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => _confirmClearAuditLog(auditLog),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Security monitoring
            _buildSectionTitle('Security Monitoring'),
            const SizedBox(height: 8),
            _buildSecurityMonitoringCard(),
            const SizedBox(height: 24),

            // Compliance checks
            _buildSectionTitle('Compliance Checks'),
            const SizedBox(height: 8),
            _buildComplianceCard(),
            const SizedBox(height: 24),

            // Security info
            _buildSectionTitle('Security Information'),
            const SizedBox(height: 8),
            Card(
              color: Colors.blue.shade50,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _infoRow('Data Storage', 'SQLite (local, encrypted via secure storage for credentials)'),
                    _infoRow('Authentication', 'Role-based access control (RBAC)'),
                    _infoRow('Audit Trail', 'All actions logged with timestamps'),
                    _infoRow('GDPR', 'Data export and deletion available'),
                    _infoRow('Input Validation', 'SQL injection and XSS protection enabled'),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSecurityMonitoringCard() {
    final monitoring = context.watch<SecurityMonitoringService>();
    final alerts = monitoring.alerts;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  monitoring.postureLevel == SecurityPostureLevel.good
                      ? Icons.verified_user
                      : monitoring.postureLevel == SecurityPostureLevel.warning
                          ? Icons.warning_amber
                          : Icons.error,
                  color: monitoring.postureLevel == SecurityPostureLevel.good
                      ? Colors.green
                      : monitoring.postureLevel == SecurityPostureLevel.warning
                          ? Colors.orange
                          : Colors.red,
                ),
                const SizedBox(width: 8),
                Text(
                  'Posture Score: ${monitoring.postureScore}/100',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                const Spacer(),
                Text('${monitoring.alertCount} alerts'),
              ],
            ),
            const SizedBox(height: 8),
            if (alerts.isEmpty)
              const Text('No security alerts. System is healthy.')
            else
              ...alerts.take(5).map((a) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Row(
                      children: [
                        Icon(
                          a.severity == SecurityAlertSeverity.critical
                              ? Icons.error
                              : a.severity == SecurityAlertSeverity.warning
                                  ? Icons.warning
                                  : Icons.info,
                          size: 16,
                          color: a.severity == SecurityAlertSeverity.critical
                              ? Colors.red
                              : a.severity == SecurityAlertSeverity.warning
                                  ? Colors.orange
                                  : Colors.blue,
                        ),
                        const SizedBox(width: 6),
                        Expanded(child: Text(a.message, style: const TextStyle(fontSize: 13))),
                      ],
                    ),
                  )),
          ],
        ),
      ),
    );
  }

  Widget _buildComplianceCard() {
    final monitoring = context.watch<SecurityMonitoringService>();
    final checks = monitoring.complianceChecks;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: checks
              .map((c) => ListTile(
                    dense: true,
                    leading: Icon(
                      c.passed ? Icons.check_circle : Icons.cancel,
                      color: c.passed ? Colors.green : Colors.red,
                      size: 20,
                    ),
                    title: Text(c.name, style: const TextStyle(fontSize: 13)),
                    subtitle: Text(c.details, style: const TextStyle(fontSize: 11)),
                  ))
              .toList(),
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Text(
      title,
      style: Theme.of(context).textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.bold,
          ),
    );
  }

  Widget _infoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 140,
            child: Text(label, style: TextStyle(color: Colors.grey.shade600, fontSize: 13)),
          ),
          Expanded(
            child: Text(value, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
          ),
        ],
      ),
    );
  }

  void _showAuditLog(AuditLogService auditLog) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) {
        return DraggableScrollableSheet(
          initialChildSize: 0.7,
          minChildSize: 0.3,
          maxChildSize: 0.95,
          expand: false,
          builder: (ctx, scrollController) {
            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    'Audit Log (${auditLog.count} entries)',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    controller: scrollController,
                    itemCount: auditLog.entries.length,
                    itemBuilder: (ctx, index) {
                      final entry = auditLog.entries[auditLog.entries.length - 1 - index];
                      return ListTile(
                        leading: Icon(_actionIcon(entry.action), size: 20),
                        title: Text(
                          '${entry.action.name.toUpperCase()} ${entry.entityType}',
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(
                          '${entry.timestamp.toString().substring(0, 19)}${entry.details != null ? ' — ${entry.details}' : ''}',
                          style: const TextStyle(fontSize: 11),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      );
                    },
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  IconData _actionIcon(AuditAction action) {
    switch (action) {
      case AuditAction.create:
        return Icons.add_circle;
      case AuditAction.read:
        return Icons.visibility;
      case AuditAction.update:
        return Icons.edit;
      case AuditAction.delete:
        return Icons.delete;
      case AuditAction.login:
        return Icons.login;
      case AuditAction.logout:
        return Icons.logout;
      case AuditAction.export:
        return Icons.download;
      case AuditAction.import:
        return Icons.upload;
      case AuditAction.permissionDenied:
        return Icons.block;
      case AuditAction.securityEvent:
        return Icons.security;
    }
  }

  Future<void> _exportAuditLog(AuditLogService auditLog) async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      final file = File('${dir.path}/audit_log_${DateTime.now().millisecondsSinceEpoch}.json');
      await file.writeAsString(auditLog.exportJson());
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Audit log exported to: ${file.path}'), backgroundColor: Colors.green),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Export failed: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  void _confirmClearAuditLog(AuditLogService auditLog) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Clear Audit Log'),
        content: const Text('Are you sure you want to delete all audit log entries?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () {
              auditLog.clear();
              Navigator.pop(ctx);
            },
            child: const Text('Clear'),
          ),
        ],
      ),
    );
  }

  void _confirmDeleteAll() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete All Data'),
        content: const Text(
          'This will permanently delete all customers, invoices, and payments. '
          'This action cannot be undone. Are you sure?',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () async {
              Navigator.pop(ctx);
              // Clear data
              final customerProvider = context.read<CustomerProvider>();
              final invoiceProvider = context.read<InvoiceProvider>();
              final auditLog = context.read<AuditLogService>();
              await customerProvider.clearAll();
              await invoiceProvider.clearAll();
              await auditLog.log(
                action: AuditAction.delete,
                entityType: 'system',
                details: 'All data deleted (GDPR Right to be Forgotten)',
              );
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('All data deleted.'), backgroundColor: Colors.red),
                );
              }
            },
            child: const Text('Delete All'),
          ),
        ],
      ),
    );
  }
}