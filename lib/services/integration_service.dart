import 'package:flutter/foundation.dart';
import 'dart:async';

/// Status of an external integration.
enum IntegrationStatus {
  connected,
  disconnected,
  error,
  syncing,
}

/// Types of external systems that can be integrated.
enum IntegrationType {
  pos,
  paymentGateway,
  accounting,
  inventory,
  crm,
}

/// Represents an external system integration.
class Integration {
  final String id;
  final String name;
  final IntegrationType type;
  final String provider; // e.g., 'Square', 'Stripe', 'Razorpay'
  IntegrationStatus status;
  DateTime? lastSyncTime;
  String? errorMessage;
  Map<String, dynamic> config;

  Integration({
    String? id,
    required this.name,
    required this.type,
    required this.provider,
    this.status = IntegrationStatus.disconnected,
    this.lastSyncTime,
    this.errorMessage,
    Map<String, dynamic>? config,
  })  : id = id ?? DateTime.now().millisecondsSinceEpoch.toString(),
        config = config ?? {};

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'type': type.name,
        'provider': provider,
        'status': status.name,
        'lastSyncTime': lastSyncTime?.toIso8601String(),
        'errorMessage': errorMessage,
        'config': config,
      };

  factory Integration.fromJson(Map<String, dynamic> json) {
    return Integration(
      id: json['id'] as String,
      name: json['name'] as String,
      type: IntegrationType.values.firstWhere(
        (t) => t.name == json['type'],
        orElse: () => IntegrationType.pos,
      ),
      provider: json['provider'] as String,
      status: IntegrationStatus.values.firstWhere(
        (s) => s.name == json['status'],
        orElse: () => IntegrationStatus.disconnected,
      ),
      lastSyncTime: json['lastSyncTime'] != null
          ? DateTime.parse(json['lastSyncTime'] as String)
          : null,
      errorMessage: json['errorMessage'] as String?,
      config: json['config'] as Map<String, dynamic>? ?? {},
    );
  }
}

/// Abstract connector for external systems.
abstract class ExternalConnector {
  String get name;
  IntegrationType get type;

  /// Connects to the external system with the given credentials.
  Future<bool> connect(Map<String, dynamic> credentials);

  /// Disconnects from the external system.
  Future<void> disconnect();

  /// Checks the connection status.
  Future<IntegrationStatus> checkStatus();

  /// Syncs data with the external system.
  Future<SyncResult> sync(Map<String, dynamic> data);

  /// Handles an incoming webhook payload.
  Future<void> handleWebhook(Map<String, dynamic> payload);
}

/// Result of a sync operation with an external system.
class SyncResult {
  final bool success;
  final int recordsPushed;
  final int recordsPulled;
  final String? errorMessage;

  SyncResult({
    required this.success,
    this.recordsPushed = 0,
    this.recordsPulled = 0,
    this.errorMessage,
  });
}

/// Retry handler with exponential backoff.
class RetryHandler {
  final int maxRetries;
  final Duration initialDelay;
  final double backoffMultiplier;

  RetryHandler({
    this.maxRetries = 3,
    this.initialDelay = const Duration(seconds: 1),
    this.backoffMultiplier = 2.0,
  });

  /// Executes an operation with retry logic.
  Future<T> execute<T>(Future<T> Function() operation) async {
    int attempt = 0;
    Duration delay = initialDelay;

    while (true) {
      try {
        return await operation();
      } catch (e) {
        attempt++;
        if (attempt >= maxRetries) {
          rethrow;
        }
        await Future.delayed(delay);
        delay = Duration(
          milliseconds: (delay.inMilliseconds * backoffMultiplier).round(),
        );
      }
    }
  }
}

/// Main integration service managing all external connections.
class IntegrationService extends ChangeNotifier {
  final List<Integration> _integrations = [];
  final Map<String, ExternalConnector> _connectors = {};
  final RetryHandler _retryHandler = RetryHandler();

  List<Integration> get integrations => List.unmodifiable(_integrations);
  int get connectedCount =>
      _integrations.where((i) => i.status == IntegrationStatus.connected).length;

  /// Registers an integration with its connector.
  void registerIntegration(Integration integration, ExternalConnector connector) {
    _integrations.add(integration);
    _connectors[integration.id] = connector;
    notifyListeners();
  }

  /// Connects to an external system.
  Future<bool> connect(String integrationId, Map<String, dynamic> credentials) async {
    final connector = _connectors[integrationId];
    final integration = _integrations.firstWhere((i) => i.id == integrationId);

    integration.status = IntegrationStatus.syncing;
    notifyListeners();

    try {
      final success = await _retryHandler.execute(() => connector!.connect(credentials));
      integration.status = success ? IntegrationStatus.connected : IntegrationStatus.error;
      integration.lastSyncTime = success ? DateTime.now() : null;
      integration.errorMessage = success ? null : 'Connection failed';
      notifyListeners();
      return success;
    } catch (e) {
      integration.status = IntegrationStatus.error;
      integration.errorMessage = e.toString();
      notifyListeners();
      return false;
    }
  }

  /// Disconnects from an external system.
  Future<void> disconnect(String integrationId) async {
    final connector = _connectors[integrationId];
    final integration = _integrations.firstWhere((i) => i.id == integrationId);

    try {
      await connector?.disconnect();
    } catch (_) {}
    integration.status = IntegrationStatus.disconnected;
    integration.errorMessage = null;
    notifyListeners();
  }

  /// Syncs data with an external system.
  Future<SyncResult> sync(String integrationId, Map<String, dynamic> data) async {
    final connector = _connectors[integrationId];
    final integration = _integrations.firstWhere((i) => i.id == integrationId);

    if (connector == null) {
      return SyncResult(success: false, errorMessage: 'Connector not found');
    }

    integration.status = IntegrationStatus.syncing;
    notifyListeners();

    try {
      final result = await _retryHandler.execute(() => connector.sync(data));
      integration.status = result.success ? IntegrationStatus.connected : IntegrationStatus.error;
      integration.lastSyncTime = result.success ? DateTime.now() : integration.lastSyncTime;
      integration.errorMessage = result.errorMessage;
      notifyListeners();
      return result;
    } catch (e) {
      integration.status = IntegrationStatus.error;
      integration.errorMessage = e.toString();
      notifyListeners();
      return SyncResult(success: false, errorMessage: e.toString());
    }
  }

  /// Checks status of all integrations.
  Future<void> checkAllStatuses() async {
    for (final integration in _integrations) {
      final connector = _connectors[integration.id];
      if (connector != null) {
        try {
          integration.status = await connector.checkStatus();
        } catch (e) {
          integration.status = IntegrationStatus.error;
          integration.errorMessage = e.toString();
        }
      }
    }
    notifyListeners();
  }

  /// Handles an incoming webhook.
  Future<void> handleWebhook(String integrationId, Map<String, dynamic> payload) async {
    final connector = _connectors[integrationId];
    if (connector != null) {
      await connector.handleWebhook(payload);
    }
  }

  /// Removes an integration.
  void removeIntegration(String integrationId) {
    _integrations.removeWhere((i) => i.id == integrationId);
    _connectors.remove(integrationId);
    notifyListeners();
  }
}