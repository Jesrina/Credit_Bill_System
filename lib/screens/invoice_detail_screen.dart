import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import '../providers/customer_provider.dart';
import '../providers/invoice_provider.dart';
import '../models/payment.dart';
import '../models/customer.dart';
import 'package:provider/provider.dart';
import '../models/invoice.dart';
import '../extensions/provider_extensions.dart';
import '../services/invoice_pdf_service.dart';
import '../widgets/message_composer.dart';


class InvoiceDetailScreen extends StatefulWidget {
  final String? invoiceId;

  const InvoiceDetailScreen({super.key, this.invoiceId});

  @override
  State<InvoiceDetailScreen> createState() => _InvoiceDetailScreenState();
}

class _InvoiceDetailScreenState extends State<InvoiceDetailScreen> {
  Future<void> _exportPdf(Invoice invoice, Customer? customer) async {
    try {
      final bytes = await InvoicePdfService.generateInvoicePdf(
        invoice: invoice,
        customer: customer,
      );
      final dir = await getApplicationDocumentsDirectory();
      final file = File('${dir.path}/invoice_${invoice.id.substring(0, 8)}.pdf');
      await file.writeAsBytes(bytes);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('PDF saved to: ${file.path}'),
            backgroundColor: Colors.green,
            duration: const Duration(seconds: 4),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to export PDF: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _changeStatus(Invoice invoice, InvoiceStatus newStatus) async {
    final success = await context.invoiceProvider.updateInvoiceStatus(
      invoice.id,
      newStatus,
    );
    if (success && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Invoice status updated to ${newStatus.name}.'),
          backgroundColor: Colors.green,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Invoice Details'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: Consumer2<InvoiceProvider, CustomerProvider>(
        builder: (context, invoiceProvider, customerProvider, child) {
          final invoiceId = widget.invoiceId;
          if (invoiceId == null || invoiceId.isEmpty) {
            return const Center(
              child: Text('No invoice selected.'),
            );
          }

          Invoice invoice;
          try {
            invoice = invoiceProvider.invoices.firstWhere(
              (inv) => inv.id == invoiceId,
            );
          } catch (_) {
            return const Center(
              child: Text('Invoice not found.'),
            );
          }

          final customer = customerProvider.getCustomerById(invoice.customerId);
          final payments = invoiceProvider.getPaymentsForInvoice(invoice.id);
          final totalPaid = invoiceProvider.getTotalPaid(invoice.id);
          final outstanding = invoiceProvider.getOutstandingBalance(invoice.id);

          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Prominent balance card
                Card(
                  color: outstanding > 0 ? Colors.red.shade50 : Colors.green.shade50,
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      children: [
                        Text(
                          outstanding > 0 ? 'Balance Due' : 'Fully Paid',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: outstanding > 0 ? Colors.red.shade700 : Colors.green.shade700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          NumberFormat.currency(locale: 'en_US', symbol: '\$').format(outstanding),
                          style: TextStyle(
                            fontSize: 32,
                            fontWeight: FontWeight.bold,
                            color: outstanding > 0 ? Colors.red.shade700 : Colors.green.shade700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Paid: ${NumberFormat.currency(locale: 'en_US', symbol: '\$').format(totalPaid)} of ${NumberFormat.currency(locale: 'en_US', symbol: '\$').format(invoice.total)}',
                          style: TextStyle(fontSize: 13, color: Colors.grey.shade700),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Invoice #${invoice.id.substring(0, 8)}',
                              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                                    fontWeight: FontWeight.bold,
                                  ),
                            ),
                            Builder(
                              builder: (context) {
                                final isPartial = invoice.status != InvoiceStatus.paid &&
                                    totalPaid > 0;
                                final displayStatus = isPartial
                                    ? 'PARTIAL'
                                    : invoice.status.name.toUpperCase();
                                final statusColor = isPartial
                                    ? Colors.orange
                                    : _statusColor(invoice.status);
                                return Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                  decoration: BoxDecoration(
                                    color: statusColor.withValues(alpha: 0.1),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Text(
                                    displayStatus,
                                    style: TextStyle(
                                      color: statusColor,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12,
                                    ),
                                  ),
                                );
                              },
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: _detailItem(
                                'Customer',
                                customer?.name ?? 'Unknown',
                                icon: Icons.person,
                              ),
                            ),
                            Expanded(
                              child: _detailItem(
                                'Due Date',
                                DateFormat('MMM dd, yyyy').format(invoice.dueDate),
                                icon: Icons.calendar_today,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: _detailItem(
                                'Payment Terms',
                                invoice.paymentTerms,
                                icon: Icons.schedule,
                              ),
                            ),
                            Expanded(
                              child: _detailItem(
                                'Created',
                                DateFormat('MMM dd, yyyy').format(invoice.createdAt),
                                icon: Icons.access_time,
                              ),
                            ),
                          ],
                        ),
                        if (invoice.notes != null && invoice.notes!.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          Text(
                            'Notes',
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              color: Colors.grey.shade700,
                              fontSize: 14,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            invoice.notes!,
                            style: TextStyle(color: Colors.grey.shade600),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // Action buttons
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _exportPdf(invoice, customer),
                        icon: const Icon(Icons.picture_as_pdf),
                        label: const Text('Export PDF'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          final phone = customer?.phone ?? '';
                          if (phone.isEmpty) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('No phone number on file for this customer.'),
                                backgroundColor: Colors.orange,
                              ),
                            );
                            return;
                          }
                          final outstanding = context.invoiceProvider
                              .getOutstandingBalance(invoice.id);
                          MessageComposer.show(
                            context,
                            phone: phone,
                            title: 'Message about Bill #${invoice.id.substring(0, 8).toUpperCase()}',
                            message:
                                'Hello ${customer?.name ?? 'Customer'},\n\n'
                                'Bill #${invoice.id.substring(0, 8).toUpperCase()}\n'
                                'Total: \$${invoice.total.toStringAsFixed(2)}\n'
                                'Balance Due: \$${outstanding.toStringAsFixed(2)}\n\n'
                                'Please arrange payment at your earliest convenience. '
                                'Thank you!\n- Credit Bill System',
                          );
                        },
                        icon: const Icon(Icons.chat_bubble_outline),
                        label: const Text('Send Message'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (invoice.status != InvoiceStatus.paid &&
                        invoice.status != InvoiceStatus.cancelled) ...[
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () => _changeStatus(invoice, InvoiceStatus.paid),
                          icon: const Icon(Icons.check_circle),
                          label: const Text('Mark Paid'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.green,
                            foregroundColor: Colors.white,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                    if (invoice.status != InvoiceStatus.cancelled) ...[
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _changeStatus(invoice, InvoiceStatus.cancelled),
                          icon: const Icon(Icons.cancel),
                          label: const Text('Cancel'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.red,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 24),

                Text(
                  'Bill Items (${invoice.itemCount})',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                ),
                const SizedBox(height: 12),
                if (invoice.items.isEmpty)
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text('No products on this invoice.'),
                    ),
                  )
                else
                  ...invoice.items.map((item) => ListTile(
                        leading: const Icon(Icons.shopping_bag_outlined),
                        title: Text(item.productName),
                      )),
                const SizedBox(height: 16),

                Text(
                  'Payment Summary',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                ),
                const SizedBox(height: 12),
                // Progress bar for paid vs total
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: invoice.total > 0
                        ? (totalPaid / invoice.total).clamp(0.0, 1.0)
                        : 0.0,
                    minHeight: 10,
                    backgroundColor: Colors.grey.shade200,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      outstanding > 0 ? Colors.orange : Colors.green,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '${(invoice.total > 0 ? (totalPaid / invoice.total * 100) : 0).toStringAsFixed(0)}% paid',
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey.shade600,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: _statusItem(
                        'Total Amount',
                        NumberFormat.currency(
                          locale: 'en_US',
                          symbol: '\$',
                        ).format(invoice.total),
                        color: Colors.grey.shade700,
                      ),
                    ),
                    Expanded(
                      child: _statusItem(
                        'Paid So Far',
                        NumberFormat.currency(
                          locale: 'en_US',
                          symbol: '\$',
                        ).format(totalPaid),
                        color: Colors.green.shade700,
                      ),
                    ),
                    Expanded(
                      child: _statusItem(
                        'Balance Left',
                        NumberFormat.currency(
                          locale: 'en_US',
                          symbol: '\$',
                        ).format(outstanding),
                        color: outstanding > 0 ? Colors.red.shade700 : Colors.green,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                if (payments.isNotEmpty) ...[
                  Text(
                    'Payment History',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                  const SizedBox(height: 8),
                  ...payments.map((payment) => _paymentHistoryItem(payment)),
                  const SizedBox(height: 16),
                ],

                if (invoice.isOverdue)
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.red.shade50,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.red.shade200),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.warning, color: Colors.red),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'This invoice is overdue. Please contact the customer for payment.',
                            style: TextStyle(color: Colors.red.shade700),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _detailItem(String label, String value, {IconData? icon}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (icon != null)
          Row(
            children: [
              Icon(icon, size: 16, color: Colors.grey.shade500),
              const SizedBox(width: 4),
            ],
          ),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: Colors.grey.shade600,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
      ],
    );
  }

  Widget _statusItem(String label, String value, {Color? color}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: Colors.grey.shade600,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
      ],
    );
  }

  Widget _paymentHistoryItem(Payment payment) {
    return ListTile(
      leading: CircleAvatar(
        backgroundColor: Colors.green.shade100,
        child: Icon(Icons.payment, color: Colors.green.shade700, size: 18),
      ),
      title: Text(
        NumberFormat.currency(locale: 'en_US', symbol: '\$').format(payment.amount),
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      subtitle: Text(
        DateFormat('MMM dd, yyyy HH:mm').format(payment.paymentDate),
        style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
      ),
      trailing: Text(
        payment.method.name.toUpperCase(),
        style: TextStyle(
          color: Colors.green.shade700,
          fontSize: 10,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Color _statusColor(InvoiceStatus status) {
    switch (status) {
      case InvoiceStatus.paid:
        return Colors.green;
      case InvoiceStatus.overdue:
        return Colors.red;
      case InvoiceStatus.sent:
        return Colors.blue;
      case InvoiceStatus.draft:
        return Colors.grey;
      case InvoiceStatus.cancelled:
        return Colors.grey.shade600;
    }
  }
}
