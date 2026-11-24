import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

/// Types of auditable actions.
enum AuditAction {
  create,
  read,
  update,
  delete,
  login,
  logout,
  export,
  import,
  permissionDenied,
  securityEvent,
}

/// An audit log entry.
class AuditEntry {
  final String id;
  final DateTime timestamp;
  final AuditAction action;
  final String entityType; // 'customer', 'invoice', 'payment', 'user', 'system'
  final String? entityId;
  final String? userId;
  final String? userName;
  final String? details;
  final String? ipAddress;

  AuditEntry({
    String? id,
    DateTime? timestamp,
    required this.action,
    required this.entityType,
    this.entityId,
    this.userId,
    this.userName,
    this.details,
    this.ipAddress,
  })  : id = id ?? DateTime.now().microsecondsSinceEpoch.toString(),
        timestamp = timestamp ?? DateTime.now();

  Map<String, dynamic> toJson() => {
        'id': id,
        'timestamp': timestamp.toIso8601String(),
        'action': action.name,
        'entityType': entityType,
        'entityId': entityId,
        'userId': userId,
        'userName': userName,
        'details': details,
        'ipAddress': ipAddress,
      };

  factory AuditEntry.fromJson(Map<String, dynamic> json) {
    return AuditEntry(
      id: json['id'] as String,
      timestamp: DateTime.parse(json['timestamp'] as String),
      action: AuditAction.values.firstWhere(
        (a) => a.name == json['action'],
        orElse: () => AuditAction.read,
      ),
      entityType: json['entityType'] as String,
      entityId: json['entityId'] as String?,
      userId: json['userId'] as String?,
      userName: json['userName'] as String?,
      details: json['details'] as String?,
      ipAddress: json['ipAddress'] as String?,
    );
  }
}

/// Service for recording and retrieving audit logs.
class AuditLogService extends ChangeNotifier {
  static const String _storageKey = 'audit_log_entries';
  static const int _maxEntries = 1000;

  final List<AuditEntry> _entries = [];

  List<AuditEntry> get entries => List.unmodifiable(_entries);
  int get count => _entries.length;

  AuditLogService() {
    _load();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw != null && raw.isNotEmpty) {
        final list = jsonDecode(raw) as List<dynamic>;
        _entries.addAll(list.map((e) => AuditEntry.fromJson(e as Map<String, dynamic>)));
      }
    } catch (e) {
      if (kDebugMode) print('Failed to load audit log: $e');
    }
    if (WidgetsBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      WidgetsBinding.instance.addPostFrameCallback((_) => notifyListeners());
    } else {
      notifyListeners();
    }
  }

  Future<void> _save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      // Keep only the most recent entries
      final toSave = _entries.length > _maxEntries
          ? _entries.sublist(_entries.length - _maxEntries)
          : _entries;
      await prefs.setString(
        _storageKey,
        jsonEncode(toSave.map((e) => e.toJson()).toList()),
      );
    } catch (e) {
      if (kDebugMode) print('Failed to save audit log: $e');
    }
  }

  /// Records an audit entry.
  Future<void> log({
    required AuditAction action,
    required String entityType,
    String? entityId,
    String? userId,
    String? userName,
    String? details,
  }) async {
    final entry = AuditEntry(
      action: action,
      entityType: entityType,
      entityId: entityId,
      userId: userId,
      userName: userName,
      details: details,
    );
    _entries.add(entry);
    notifyListeners();
    await _save();
  }

  /// Returns entries filtered by action type.
  List<AuditEntry> getByAction(AuditAction action) {
    return _entries.where((e) => e.action == action).toList();
  }

  /// Returns entries filtered by entity type.
  List<AuditEntry> getByEntityType(String entityType) {
    return _entries.where((e) => e.entityType == entityType).toList();
  }

  /// Returns entries within a date range.
  List<AuditEntry> getByDateRange(DateTime start, DateTime end) {
    return _entries.where((e) => e.timestamp.isAfter(start) && e.timestamp.isBefore(end)).toList();
  }

  /// Clears all audit log entries.
  Future<void> clear() async {
    _entries.clear();
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_storageKey);
  }

  /// Exports audit log as JSON string.
  String exportJson() {
    return jsonEncode(_entries.map((e) => e.toJson()).toList());
  }
}