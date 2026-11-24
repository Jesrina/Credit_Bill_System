import 'package:flutter/material.dart';
import '../services/integration_service.dart';
import '../services/pos_connector.dart';
import '../services/payment_gateway_connector.dart';
import 'package:provider/provider.dart';

class IntegrationManagementScreen extends StatefulWidget {
  const IntegrationManagementScreen({super.key});

  @override
  State<IntegrationManagementScreen> createState() => _IntegrationManagementScreenState();
}

class _IntegrationManagementScreenState extends State<IntegrationManagementScreen> {
  @override
  void initState() {
    super.initState();
    // Defer registration to after the first frame to avoid
    // calling notifyListeners() on IntegrationService during build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _registerIntegrations();
    });
  }

  void _registerIntegrations() {
    final service = context.read<IntegrationService>();

    if (service.integrations.isEmpty) {
      // Register available integrations
      final square = Integration(
        name: 'Square POS',
        type: IntegrationType.pos,
        provider: 'Square',
      );
      service.registerIntegration(square, SquarePosConnector());

      final genericPos = Integration(
        name: 'Generic POS',
        type: IntegrationType.pos,
        provider: 'Custom',
      );
      service.registerIntegration(genericPos, GenericPosConnector());

      final razorpay = Integration(
        name: 'Razorpay',
        type: IntegrationType.paymentGateway,
        provider: 'Razorpay',
      );
      service.registerIntegration(razorpay, RazorpayConnector());

      final stripe = Integration(
        name: 'Stripe',
        type: IntegrationType.paymentGateway,
        provider: 'Stripe',
      );
      service.registerIntegration(stripe, StripeConnector());
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Integrations'),
      ),
      body: Consumer<IntegrationService>(
        builder: (context, service, child) {
          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: service.integrations.length,
            itemBuilder: (context, index) {
              final integration = service.integrations[index];
              return _IntegrationCard(
                integration: integration,
                onConnect: () => _showConnectDialog(integration, service),
                onDisconnect: () => service.disconnect(integration.id),
                onSync: () => _syncIntegration(integration, service),
              );
            },
          );
        },
      ),
    );
  }

  Future<void> _syncIntegration(Integration integration, IntegrationService service) async {
    final result = await service.sync(integration.id, {'invoices': [], 'customers': []});
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(result.success
              ? 'Synced: ${result.recordsPushed} pushed, ${result.recordsPulled} pulled'
              : 'Sync failed: ${result.errorMessage}'),
          backgroundColor: result.success ? Colors.green : Colors.red,
        ),
      );
    }
  }

  void _showConnectDialog(Integration integration, IntegrationService service) {
    final credentials = <String, TextEditingController>{};

    // Build credential fields based on integration type
    if (integration.provider == 'Square') {
      credentials['accessToken'] = TextEditingController();
      credentials['locationId'] = TextEditingController();
    } else if (integration.provider == 'Custom') {
      credentials['baseUrl'] = TextEditingController();
      credentials['apiKey'] = TextEditingController();
    } else if (integration.provider == 'Razorpay') {
      credentials['keyId'] = TextEditingController();
      credentials['keySecret'] = TextEditingController();
    } else if (integration.provider == 'Stripe') {
      credentials['secretKey'] = TextEditingController();
      credentials['publishableKey'] = TextEditingController();
    }

    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: Text('Connect ${integration.name}'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: credentials.entries.map((entry) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: TextField(
                    controller: entry.value,
                    decoration: InputDecoration(
                      labelText: entry.key,
                    ),
                    obscureText: entry.key.toLowerCase().contains('secret') ||
                        entry.key.toLowerCase().contains('key'),
                  ),
                );
              }).toList(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                final creds = credentials.map((k, v) => MapEntry(k, v.text));
                Navigator.pop(ctx);
                final success = await service.connect(integration.id, creds);
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(success
                          ? 'Connected to ${integration.name}'
                          : 'Failed to connect'),
                      backgroundColor: success ? Colors.green : Colors.red,
                    ),
                  );
                }
              },
              child: const Text('Connect'),
            ),
          ],
        );
      },
    );
  }
}

class _IntegrationCard extends StatelessWidget {
  final Integration integration;
  final VoidCallback onConnect;
  final VoidCallback onDisconnect;
  final VoidCallback onSync;

  const _IntegrationCard({
    required this.integration,
    required this.onConnect,
    required this.onDisconnect,
    required this.onSync,
  });

  @override
  Widget build(BuildContext context) {
    final statusColor = _statusColor(integration.status);
    final typeIcon = integration.type == IntegrationType.pos
        ? Icons.point_of_sale
        : Icons.payment;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: statusColor.withValues(alpha: 0.1),
                  child: Icon(typeIcon, color: statusColor, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        integration.name,
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                      ),
                      Text(
                        integration.provider,
                        style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    integration.status.name.toUpperCase(),
                    style: TextStyle(color: statusColor, fontSize: 11, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            if (integration.lastSyncTime != null) ...[
              const SizedBox(height: 8),
              Text(
                'Last sync: ${_formatDate(integration.lastSyncTime!)}',
                style: TextStyle(color: Colors.grey.shade500, fontSize: 12),
              ),
            ],
            if (integration.errorMessage != null) ...[
              const SizedBox(height: 8),
              Text(
                integration.errorMessage!,
                style: TextStyle(color: Colors.red.shade600, fontSize: 12),
              ),
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                if (integration.status != IntegrationStatus.connected)
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: onConnect,
                      icon: const Icon(Icons.link, size: 18),
                      label: const Text('Connect'),
                    ),
                  )
                else ...[
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: onDisconnect,
                      icon: const Icon(Icons.link_off, size: 18),
                      label: const Text('Disconnect'),
                      style: OutlinedButton.styleFrom(foregroundColor: Colors.red),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: onSync,
                      icon: const Icon(Icons.sync, size: 18),
                      label: const Text('Sync'),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  Color _statusColor(IntegrationStatus status) {
    switch (status) {
      case IntegrationStatus.connected:
        return Colors.green;
      case IntegrationStatus.disconnected:
        return Colors.grey;
      case IntegrationStatus.error:
        return Colors.red;
      case IntegrationStatus.syncing:
        return Colors.blue;
    }
  }

  String _formatDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year} ${date.hour}:${date.minute.toString().padLeft(2, '0')}';
  }
}