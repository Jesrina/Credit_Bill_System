import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/customer.dart';
import '../models/invoice.dart';
import '../providers/auth_provider.dart';
import '../providers/customer_provider.dart';
import '../providers/invoice_provider.dart';
import '../models/role.dart';

class MyPurchasesScreen extends StatefulWidget {
  const MyPurchasesScreen({super.key});

  @override
  State<MyPurchasesScreen> createState() => _MyPurchasesScreenState();
}

class _MyPurchasesScreenState extends State<MyPurchasesScreen> {
  Customer? _selfCustomer;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final auth = context.watch<AuthProvider>();
    final cp = context.watch<CustomerProvider>();
    if (auth.currentRole == UserRole.customer && auth.currentUser != null) {
      final user = auth.currentUser!;
      Customer? match;
      // Match by email first, then by name as a fallback.
      try {
        match = cp.allCustomers.firstWhere(
          (c) => c.email.toLowerCase() == user.email.toLowerCase(),
        );
      } catch (_) {
        try {
          match = cp.allCustomers.firstWhere(
            (c) => c.name.toLowerCase() == user.name.toLowerCase(),
          );
        } catch (_) {
          match = null;
        }
      }
      _selfCustomer = match;
    } else {
      _selfCustomer = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final ip = context.watch<InvoiceProvider>();
    final isCustomer = auth.currentRole == UserRole.customer;

    if (!ip.isInitialized) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    if (!isCustomer) {
      return const Scaffold(
        body: Center(child: Text('This page is for customers only.')),
      );
    }

    if (_selfCustomer == null) {
      return const Scaffold(
        body: Center(child: Text('No customer profile linked to your account.')),
      );
    }

    final customer = _selfCustomer!;
    final invoices = ip.invoices
        .where((inv) => inv.customerId == customer.id)
        .toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

    // Aggregate item contributions to outstanding balance.
    final Map<String, double> itemBalance = {};
    double totalBalance = 0;
    for (final inv in invoices) {
      final outstanding = ip.getOutstandingBalance(inv.id);
      if (outstanding <= 0 || inv.total <= 0) continue;
      totalBalance += outstanding;
      final ratio = outstanding / inv.total;
      for (final it in inv.items) {
        final name = it.productName.isEmpty ? 'Item' : it.productName;
        itemBalance[name] = (itemBalance[name] ?? 0) + it.lineTotal * ratio;
      }
    }

    final currency = NumberFormat.currency(locale: 'en_US', symbol: '\$');

    return Scaffold(
      appBar: AppBar(title: const Text('My Purchases & Balance')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Summary card
            Card(
              color: Colors.indigo.shade50,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      customer.name,
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 4),
                    Text('Total Balance Owed', style: TextStyle(color: Colors.grey.shade600)),
                    Text(
                      currency.format(totalBalance),
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                        color: totalBalance > 0 ? Colors.red.shade700 : Colors.green.shade700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(child: _miniStat('Invoices', invoices.length.toString())),
                        Expanded(child: _miniStat('Paid', invoices.where((i) => i.status == InvoiceStatus.paid).length.toString())),
                        Expanded(child: _miniStat('Unpaid', invoices.where((i) => i.status != InvoiceStatus.paid && i.status != InvoiceStatus.cancelled).length.toString())),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Items causing balance
            if (itemBalance.isNotEmpty) ...[
              Text('Items contributing to your balance',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: Column(
                    children: itemBalance.entries
                        .map((e) => ListTile(
                              dense: true,
                              leading: const Icon(Icons.shopping_bag_outlined, size: 20),
                              title: Text(e.key),
                              trailing: Text(
                                currency.format(e.value),
                                style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.red),
                              ),
                            ))
                        .toList(),
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ],

            // Invoice list with items
            Text('Purchased Items',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            if (invoices.isEmpty)
              const Card(child: Padding(padding: EdgeInsets.all(16), child: Text('No purchases yet.')))
            else
              ...invoices.map((inv) {
                final outstanding = ip.getOutstandingBalance(inv.id);
                final paid = inv.total - outstanding;
                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: ExpansionTile(
                    title: Text('Invoice #${inv.id.substring(0, 8).toUpperCase()}'),
                    subtitle: Text(
                      '${DateFormat('MMM dd, yyyy').format(inv.createdAt)} • ${inv.status.name.toUpperCase()}',
                      style: const TextStyle(fontSize: 12),
                    ),
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            ...inv.items.map((it) => ListTile(
                                  dense: true,
                                  leading: const Icon(Icons.check_circle_outline, size: 18),
                                  title: Text(it.productName),
                                  trailing: Text(
                                    '${it.quantity} × ${currency.format(it.unitPrice)} = ${currency.format(it.lineTotal)}',
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                )),
                            const Divider(),
                            _row('Total', currency.format(inv.total)),
                            _row('Paid', currency.format(paid)),
                            _row('Balance', currency.format(outstanding),
                                color: outstanding > 0 ? Colors.red : Colors.green),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }

  Widget _miniStat(String label, String value) {
    return Column(
      children: [
        Text(value, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        Text(label, style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
      ],
    );
  }

  Widget _row(String label, String value, {Color? color}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(color: Colors.grey.shade700)),
          Text(value, style: TextStyle(fontWeight: FontWeight.bold, color: color)),
        ],
      ),
    );
  }
}
