import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../providers/customer_provider.dart';
import '../providers/invoice_provider.dart';
import '../providers/auth_provider.dart';
import '../models/role.dart';
import 'package:provider/provider.dart';
import '../models/customer.dart';

class CustomerListScreen extends StatefulWidget {
  const CustomerListScreen({super.key});

  @override
  State<CustomerListScreen> createState() => _CustomerListScreenState();
}

class _CustomerListScreenState extends State<CustomerListScreen> {
  String _searchQuery = '';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Customers'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () {
              Provider.of<CustomerProvider>(context, listen: false).refresh();
            },
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              decoration: InputDecoration(
                hintText: 'Search customers by name or email...',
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
          Expanded(
            child: Consumer<CustomerProvider>(
              builder: (context, provider, child) {
                final auth = context.watch<AuthProvider>();
                final isCustomer = auth.currentRole == UserRole.customer;
                final customers = isCustomer && auth.currentUser != null
                    ? provider.customers.where((c) => c.email.toLowerCase() == auth.currentUser!.email.toLowerCase()).toList()
                    : provider.customers;

                if (!provider.isInitialized) {
                  return const Center(child: CircularProgressIndicator());
                }

                if (customers.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.people_outline,
                          size: 64,
                          color: Colors.grey.shade300,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'No customers found',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Add your first customer to get started.',
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                color: Colors.grey.shade600,
                              ),
                        ),
                        const SizedBox(height: 24),
                        ElevatedButton.icon(
                          onPressed: () => Navigator.pushNamed(
                            context,
                            '/customer-form/new',
                          ),
                          icon: const Icon(Icons.person_add),
                          label: const Text('Add Customer'),
                        ),
                      ],
                    ),
                  );
                }

                final filtered = customers.where((c) {
                  final query = _searchQuery.toLowerCase();
                  return c.name.toLowerCase().contains(query) ||
                      c.email.toLowerCase().contains(query) ||
                      c.phone.contains(query);
                }).toList();

                return ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: filtered.length,
                  itemBuilder: (context, index) {
                    final customer = filtered[index];
                    return CustomerCard(
                      customer: customer,
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () async {
          final result = await Navigator.pushNamed(context, '/customer-form/new');
          if (result == true && mounted) {
            // ignore: use_build_context_synchronously
            Provider.of<CustomerProvider>(context, listen: false).refresh();
          }
        },
        child: const Icon(Icons.person_add),
      ),
    );
  }
}

class CustomerCard extends StatelessWidget {
  final Customer customer;

  const CustomerCard({super.key, required this.customer});

  @override
  Widget build(BuildContext context) {
    final invoiceProvider = context.watch<InvoiceProvider>();
    final customerInvoices = invoiceProvider.invoices
        .where((inv) => inv.customerId == customer.id)
        .toList();
    final totalPurchased = customerInvoices.fold<double>(0.0, (s, i) => s + i.total);
    final totalPaid = customerInvoices.fold<double>(
        0.0, (s, i) => s + invoiceProvider.getTotalPaid(i.id));
    final outstandingBalance = totalPurchased - totalPaid;
    final availableCredit = customer.creditLimit - outstandingBalance;
    final hasLowCredit = availableCredit < 1000;

        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          child: InkWell(
            onTap: () => Navigator.pushNamed(
              context,
              '/customer-form/${customer.id}',
            ),
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  CircleAvatar(
                    backgroundColor: Colors.indigo.shade100,
                    child: Text(
                      customer.name.isNotEmpty ? customer.name[0].toUpperCase() : '?',
                      style: const TextStyle(
                        color: Colors.indigo,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          customer.name,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          customer.email,
                          style: TextStyle(
                            color: Colors.grey.shade600,
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            _infoChip(
                              context,
                              'Credit Limit',
                              NumberFormat.currency(
                                locale: 'en_US',
                                symbol: '\$',
                              ).format(customer.creditLimit),
                              color: Colors.indigo,
                            ),
                            const SizedBox(width: 8),
                            _infoChip(
                              context,
                              'Score',
                              '${customer.creditScore.toInt()}',
                              color: customer.creditScore >= 70
                                  ? Colors.green
                                  : customer.creditScore >= 40
                                      ? Colors.orange
                                      : Colors.red,
                            ),
                            if (hasLowCredit) ...[
                              const SizedBox(width: 8),
                              _infoChip(
                                context,
                                'Low Credit',
                                '',
                                color: Colors.orange,
                                isSmall: true,
                              ),
                            ],
                          ],
                        ),
                        if (outstandingBalance > 0 || totalPurchased > 0) ...[
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              _miniStat('Purchased', NumberFormat.currency(locale: 'en_US', symbol: '\$').format(totalPurchased)),
                              const SizedBox(width: 12),
                              _miniStat('Paid', NumberFormat.currency(locale: 'en_US', symbol: '\$').format(totalPaid)),
                              const SizedBox(width: 12),
                              _miniStat('Balance Owed', NumberFormat.currency(locale: 'en_US', symbol: '\$').format(outstandingBalance), color: outstandingBalance > 0 ? Colors.red : Colors.green),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        'Available',
                        style: TextStyle(
                          color: Colors.grey.shade500,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        NumberFormat.currency(
                          locale: 'en_US',
                          symbol: '\$',
                        ).format(availableCredit),
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                          color: availableCredit < 0
                              ? Colors.red
                              : availableCredit < 1000
                                  ? Colors.orange
                                  : Colors.green.shade700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(width: 16),
                  Icon(
                    Icons.chevron_right,
                    color: Colors.grey.shade400,
                  ),
                ],
              ),
            ),
          ),
        );
  }

  Widget _miniStat(String label, String value, {Color? color}) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(fontSize: 10, color: Colors.grey.shade600, fontWeight: FontWeight.w500)),
          Text(value, style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: color ?? Colors.grey.shade800)),
        ],
      ),
    );
  }

  Widget _infoChip(
    BuildContext context,
    String label,
    String value, {
    Color? color,
    bool isSmall = false,
  }) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: isSmall ? 6 : 8,
        vertical: isSmall ? 4 : 6,
      ),
      decoration: BoxDecoration(
        color: (color ?? Colors.indigo).withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              color: color ?? Colors.indigo,
              fontSize: isSmall ? 8 : 10,
              fontWeight: FontWeight.bold,
            ),
          ),
          if (value.isNotEmpty)
            Text(
              value,
              style: TextStyle(
                color: color ?? Colors.indigo,
                fontSize: isSmall ? 10 : 12,
                fontWeight: FontWeight.bold,
              ),
            ),
        ],
      ),
    );
  }
}
