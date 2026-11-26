import 'package:flutter/material.dart';
import '../providers/customer_provider.dart';
import '../providers/invoice_provider.dart';
import '../providers/auth_provider.dart';
import '../models/role.dart';
import '../models/invoice.dart';
import '../models/customer.dart';
import '../widgets/message_composer.dart';
import 'package:provider/provider.dart';

class RemindersScreen extends StatefulWidget {
  const RemindersScreen({super.key});

  @override
  State<RemindersScreen> createState() => _RemindersScreenState();
}

class _RemindersScreenState extends State<RemindersScreen> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Payment Reminders'),
      ),
      body: Consumer2<InvoiceProvider, CustomerProvider>(
        builder: (context, invoiceProvider, customerProvider, child) {
          if (!invoiceProvider.isInitialized) {
            return const Center(child: CircularProgressIndicator());
          }

          final auth = context.watch<AuthProvider>();
          final isCustomer = auth.currentRole == UserRole.customer;
          Customer? selfCustomer;
          if (isCustomer && auth.currentUser != null) {
            try {
              selfCustomer = customerProvider.allCustomers.firstWhere(
                (c) => c.email.toLowerCase() == auth.currentUser!.email.toLowerCase(),
              );
            } catch (_) {
              selfCustomer = null;
            }
          }

          final overdueInvoices = isCustomer && selfCustomer != null
              ? invoiceProvider.overdueInvoices
                  .where((inv) => inv.customerId == selfCustomer!.id)
                  .toList()
              : invoiceProvider.overdueInvoices;

          if (overdueInvoices.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.check_circle_outline, size: 64, color: Colors.green.shade300),
                  const SizedBox(height: 16),
                  Text(
                    'No overdue invoices',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'All invoices are up to date.',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Colors.grey.shade600,
                        ),
                  ),
                ],
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: overdueInvoices.length,
            itemBuilder: (context, index) {
              final invoice = overdueInvoices[index];
              final customer = customerProvider.getCustomerById(invoice.customerId);
              final outstanding = invoiceProvider.getOutstandingBalance(invoice.id);
              final lateFee = invoiceProvider.calculateLateFee(invoice.id, 0.05);

              return _ReminderCard(
                invoice: invoice,
                customer: customer,
                outstanding: outstanding,
                lateFee: lateFee,
                onApplyLateFee: () async {
                  final applied = await invoiceProvider.applyLateFee(invoice.id);
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(applied > 0
                            ? 'Late fee of \$${applied.toStringAsFixed(2)} applied.'
                            : 'No late fee applied.'),
                        backgroundColor: applied > 0 ? Colors.green : Colors.orange,
                      ),
                    );
                  }
                },
              );
            },
          );
        },
      ),
    );
  }
}

class _ReminderCard extends StatelessWidget {
  final Invoice invoice;
  final Customer? customer;
  final double outstanding;
  final double lateFee;
  final VoidCallback onApplyLateFee;

  const _ReminderCard({
    required this.invoice,
    required this.customer,
    required this.outstanding,
    required this.lateFee,
    required this.onApplyLateFee,
  });

  @override
  Widget build(BuildContext context) {
    final daysOverdue = DateTime.now().difference(invoice.dueDate).inDays;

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
                  backgroundColor: Colors.red.shade100,
                  child: Icon(Icons.warning, color: Colors.red.shade700, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Invoice #${invoice.id.substring(0, 8).toUpperCase()}',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                      Text(
                        customer?.name ?? 'Unknown Customer',
                        style: TextStyle(color: Colors.grey.shade600, fontSize: 14),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.red.shade100,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    '$daysOverdue days overdue',
                    style: TextStyle(
                      color: Colors.red.shade800,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _infoItem('Outstanding', '\$${outstanding.toStringAsFixed(2)}'),
                ),
                Expanded(
                  child: _infoItem('Late Fee (5%)', '\$${lateFee.toStringAsFixed(2)}'),
                ),
                Expanded(
                  child: _infoItem('Phone', customer?.phone ?? 'N/A'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: onApplyLateFee,
                    icon: const Icon(Icons.add, size: 16),
                    label: const Text('Apply Late Fee', style: TextStyle(fontSize: 12)),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.orange.shade800,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () {
                      final phone = customer?.phone ?? '';
                      if (phone.isEmpty) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('No phone number on file.'),
                            backgroundColor: Colors.orange,
                          ),
                        );
                        return;
                      }
                      MessageComposer.show(
                        context,
                        phone: phone,
                        title: 'Payment Reminder via SMS',
                        message: _reminderText(),
                      );
                    },
                    icon: const Icon(Icons.sms, size: 16),
                    label: const Text('Send SMS', style: TextStyle(fontSize: 12)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blue,
                      foregroundColor: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () {
                      final phone = customer?.phone ?? '';
                      if (phone.isEmpty) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('No phone number on file.'),
                            backgroundColor: Colors.orange,
                          ),
                        );
                        return;
                      }
                      MessageComposer.show(
                        context,
                        phone: phone,
                        title: 'Payment Reminder via WhatsApp',
                        message: _reminderText(),
                      );
                    },
                    icon: const Icon(Icons.chat, size: 16),
                    label: const Text('WhatsApp', style: TextStyle(fontSize: 12)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green.shade700,
                      foregroundColor: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// Pre-filled payment reminder message for SMS / WhatsApp.
  String _reminderText() {
    final name = customer?.name ?? 'Customer';
    final total = outstanding + lateFee;
    return 'Hello $name,\n\n'
        'This is a friendly reminder that payment is overdue for '
        'Invoice #${invoice.id.substring(0, 8).toUpperCase()}.\n\n'
        'Outstanding: \$${outstanding.toStringAsFixed(2)}\n'
        'Late Fee (5%): \$${lateFee.toStringAsFixed(2)}\n'
        'Total Due: \$${total.toStringAsFixed(2)}\n\n'
        'Please arrange payment at your earliest convenience. '
        'Thank you!\n- Credit Bill System';
  }

  Widget _infoItem(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            color: Colors.grey.shade600,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
        ),
      ],
    );
  }
}