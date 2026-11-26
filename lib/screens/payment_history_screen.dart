import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../providers/customer_provider.dart';
import '../providers/invoice_provider.dart';
import '../providers/auth_provider.dart';
import '../models/role.dart';
import '../models/payment.dart';
import '../models/customer.dart';
import '../models/invoice.dart';
import '../models/bill_item.dart';
import 'package:provider/provider.dart';

class PaymentHistoryScreen extends StatefulWidget {
  const PaymentHistoryScreen({super.key});

  @override
  State<PaymentHistoryScreen> createState() => _PaymentHistoryScreenState();
}

class _PaymentHistoryScreenState extends State<PaymentHistoryScreen> {
  String _searchQuery = '';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Payment History'),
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

          // Collect all payments across all invoices (filtered for customers)
          final allPayments = <Payment>[];
          for (final invoice in invoiceProvider.invoices) {
            if (isCustomer && selfCustomer != null && invoice.customerId != selfCustomer.id) {
              continue;
            }
            allPayments.addAll(invoiceProvider.getPaymentsForInvoice(invoice.id));
          }
          // Sort by date (newest first)
          allPayments.sort((a, b) => b.paymentDate.compareTo(a.paymentDate));

          // Apply search filter
          final filtered = _searchQuery.isEmpty
              ? allPayments
              : allPayments.where((p) {
                  final customer = customerProvider.getCustomerById(p.customerId);
                  final customerName = customer?.name.toLowerCase() ?? '';
                  return customerName.contains(_searchQuery.toLowerCase()) ||
                      p.id.toLowerCase().contains(_searchQuery.toLowerCase()) ||
                      (p.referenceNumber?.toLowerCase().contains(_searchQuery.toLowerCase()) ?? false);
                }).toList();

          if (filtered.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.payment, size: 64, color: Colors.grey.shade300),
                  const SizedBox(height: 16),
                  Text(
                    'No payments recorded',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _searchQuery.isNotEmpty
                        ? 'No payments match your search.'
                        : 'Record a payment to see it here.',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Colors.grey.shade600,
                        ),
                  ),
                ],
              ),
            );
          }

          // Calculate total
          final totalPaid = filtered.fold(0.0, (sum, p) => sum + p.amount);

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: TextField(
                  decoration: InputDecoration(
                    hintText: 'Search by customer or reference...',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _searchQuery.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear),
                            onPressed: () => setState(() => _searchQuery = ''),
                          )
                        : null,
                  ),
                  onChanged: (value) => setState(() => _searchQuery = value),
                ),
              ),
              // Summary bar
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                color: Colors.green.shade50,
                child: Row(
                  children: [
                    Icon(Icons.check_circle, color: Colors.green.shade700, size: 20),
                    const SizedBox(width: 8),
                    Text(
                      '${filtered.length} payment(s) — Total: ${NumberFormat.currency(locale: 'en_US', symbol: '\$').format(totalPaid)}',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: Colors.green.shade800,
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  itemCount: filtered.length,
                  itemBuilder: (context, index) {
                    final payment = filtered[index];
                    final customer = customerProvider.getCustomerById(payment.customerId);
                    Invoice? invoice;
                    try {
                      invoice = invoiceProvider.invoices.firstWhere((i) => i.id == payment.invoiceId);
                    } catch (_) {
                      invoice = null;
                    }
                    return _PaymentCard(payment: payment, customer: customer, items: invoice?.items ?? []);
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _PaymentCard extends StatelessWidget {
  final Payment payment;
  final Customer? customer;
  final List<BillItem> items;

  const _PaymentCard({required this.payment, required this.customer, this.items = const []});

  @override
  Widget build(BuildContext context) {
    final itemSummary = items.isEmpty
        ? null
        : items.map((i) => '${i.productName} (×${i.quantity})').join(', ');
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: Colors.green.shade100,
          child: Icon(_methodIcon(payment.method), color: Colors.green.shade700, size: 20),
        ),
        title: Row(
          children: [
            Text(
              NumberFormat.currency(locale: 'en_US', symbol: '\$').format(payment.amount),
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.blue.shade50,
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                payment.method.name.toUpperCase(),
                style: TextStyle(
                  color: Colors.blue.shade700,
                  fontSize: 9,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 2),
            Text(
              customer?.name ?? 'Unknown Customer',
              style: TextStyle(color: Colors.grey.shade700, fontSize: 13),
            ),
            Text(
              DateFormat('MMM dd, yyyy HH:mm').format(payment.paymentDate),
              style: TextStyle(color: Colors.grey.shade500, fontSize: 11),
            ),
            if (payment.referenceNumber != null && payment.referenceNumber!.isNotEmpty)
              Text(
                'Ref: ${payment.referenceNumber}',
                style: TextStyle(color: Colors.grey.shade500, fontSize: 11),
              ),
            if (payment.notes != null && payment.notes!.isNotEmpty)
              Text(
                payment.notes!,
                style: TextStyle(color: Colors.grey.shade500, fontSize: 11, fontStyle: FontStyle.italic),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            if (itemSummary != null)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  'Items: $itemSummary',
                  style: TextStyle(color: Colors.indigo.shade700, fontSize: 11, fontWeight: FontWeight.w500),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
        ),
        trailing: Text(
          'Bill #${payment.invoiceId.substring(0, 6)}',
          style: TextStyle(color: Colors.grey.shade400, fontSize: 11),
        ),
      ),
    );
  }

  IconData _methodIcon(PaymentMethod method) {
    switch (method) {
      case PaymentMethod.cash:
        return Icons.payments_outlined;
      case PaymentMethod.digitalWallet:
        return Icons.qr_code_2;
      case PaymentMethod.bankTransfer:
        return Icons.account_balance;
      case PaymentMethod.creditCard:
        return Icons.credit_card;
    }
  }
}