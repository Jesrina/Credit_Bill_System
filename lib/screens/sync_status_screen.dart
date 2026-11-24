import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../services/sync_service.dart';
import '../services/connectivity_service.dart';
import 'package:provider/provider.dart';

class SyncStatusScreen extends StatefulWidget {
  const SyncStatusScreen({super.key});

  @override
  State<SyncStatusScreen> createState() => _SyncStatusScreenState();
}

class _SyncStatusScreenState extends State<SyncStatusScreen> {
  SyncResult? _lastResult;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Sync Status'),
      ),
      body: Consumer2<SyncService, ConnectivityService>(
        builder: (context, syncService, connectivity, child) {
          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Connectivity status
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        Icon(
                          connectivity.isOnline ? Icons.cloud_done : Icons.cloud_off,
                          color: connectivity.isOnline ? Colors.green : Colors.orange,
                          size: 32,
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                connectivity.isOnline ? 'Online' : 'Offline',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                  color: connectivity.isOnline ? Colors.green.shade700 : Colors.orange.shade700,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                connectivity.isOnline
                                    ? 'Connected to server. Sync available.'
                                    : 'Working offline. Changes saved locally.',
                                style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
                              ),
                            ],
                          ),
                        ),
                        TextButton(
                          onPressed: () => connectivity.toggleConnectivity(),
                          child: Text(connectivity.isOnline ? 'Go Offline' : 'Go Online'),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // Sync status
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.sync, color: Colors.indigo, size: 24),
                            const SizedBox(width: 8),
                            Text(
                              'Synchronization',
                              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.bold,
                                  ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        _infoRow('Last Sync', syncService.lastSyncTime != null
                            ? DateFormat('MMM dd, yyyy HH:mm').format(syncService.lastSyncTime!)
                            : 'Never'),
                        _infoRow('Pending Changes', syncService.pendingCount.toString()),
                        _infoRow('Conflicts', syncService.conflicts.length.toString()),
                        _infoRow('Conflict Strategy', _strategyLabel(syncService.conflictStrategy)),
                        const SizedBox(height: 16),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            onPressed: syncService.isSyncing || !connectivity.isOnline
                                ? null
                                : () async {
                                    final result = await syncService.sync();
                                    setState(() => _lastResult = result);
                                    if (mounted && context.mounted) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(
                                          content: Text(result.message),
                                          backgroundColor: result.success ? Colors.green : Colors.red,
                                        ),
                                      );
                                    }
                                  },
                            icon: syncService.isSyncing
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                  )
                                : const Icon(Icons.sync),
                            label: Text(syncService.isSyncing ? 'Syncing...' : 'Sync Now'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // Conflict resolution strategy
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Conflict Resolution',
                          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                        ),
                        const SizedBox(height: 8),
                        DropdownButton<ConflictResolution>(
                          value: syncService.conflictStrategy,
                          isExpanded: true,
                          items: ConflictResolution.values.map((strategy) {
                            return DropdownMenuItem<ConflictResolution>(
                              value: strategy,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(_strategyLabel(strategy)),
                                  Text(
                                    _strategyDescription(strategy),
                                    style: const TextStyle(fontSize: 11, color: Colors.grey),
                                  ),
                                ],
                              ),
                            );
                          }).toList(),
                          onChanged: (value) {
                            if (value != null) syncService.setConflictStrategy(value);
                          },
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // Last sync result
                if (_lastResult != null) ...[
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Last Sync Result',
                            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                          ),
                          const SizedBox(height: 8),
                          _infoRow('Status', _lastResult!.success ? 'Success' : 'Failed'),
                          _infoRow('Pushed', _lastResult!.pushed.toString()),
                          _infoRow('Pulled', _lastResult!.pulled.toString()),
                          _infoRow('Conflicts Resolved', _lastResult!.conflictsResolved.toString()),
                        ],
                      ),
                    ),
                  ),
                ],

                const SizedBox(height: 16),

                // Offline-first info
                Card(
                  color: Colors.blue.shade50,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.info_outline, color: Colors.blue.shade700),
                            const SizedBox(width: 8),
                            Text(
                              'Offline-First Architecture',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: Colors.blue.shade700,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'All data is saved locally in SQLite first. Changes are queued '
                          'and synced to the server when online. The app works fully offline.',
                          style: TextStyle(color: Colors.blue.shade700, fontSize: 13),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _infoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(color: Colors.grey.shade600, fontSize: 14)),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
        ],
      ),
    );
  }

  String _strategyLabel(ConflictResolution strategy) {
    switch (strategy) {
      case ConflictResolution.lastWriteWins:
        return 'Last Write Wins';
      case ConflictResolution.serverWins:
        return 'Server Wins';
      case ConflictResolution.clientWins:
        return 'Client Wins';
      case ConflictResolution.merge:
        return 'Merge';
    }
  }

  String _strategyDescription(ConflictResolution strategy) {
    switch (strategy) {
      case ConflictResolution.lastWriteWins:
        return 'Keeps the version with the latest timestamp';
      case ConflictResolution.serverWins:
        return 'Always keeps the server version';
      case ConflictResolution.clientWins:
        return 'Always keeps the local version';
      case ConflictResolution.merge:
        return 'Merges both versions field-by-field';
    }
  }
}