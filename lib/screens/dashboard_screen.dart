import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../providers/customer_provider.dart';
import '../providers/invoice_provider.dart';
import '../providers/auth_provider.dart';
import '../models/role.dart';
import '../services/connectivity_service.dart';
import 'package:provider/provider.dart';
import '../models/customer.dart';
import '../models/invoice.dart';
import '../main.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> with RouteAware {

  @override
  void initState() {
    super.initState();
    // Load fresh data when dashboard first opens
    WidgetsBinding.instance.addPostFrameCallback((_) => _refreshData());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    routeObserver.subscribe(this, ModalRoute.of(context)!);
  }

  @override
  void dispose() {
    routeObserver.unsubscribe(this);
    super.dispose();
  }

  /// Called when the user pops back to this dashboard screen.
  @override
  void didPopNext() {
    _refreshData();
  }

  Future<void> _refreshData() async {
    if (!mounted) return;
    final cp = Provider.of<CustomerProvider>(context, listen: false);
    final ip = Provider.of<InvoiceProvider>(context, listen: false);
    await Future.wait([cp.refresh(), ip.refresh()]);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Dashboard'),
        actions: [
          Consumer<AuthProvider>(
            builder: (context, auth, _) {
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      auth.currentUser != null
                          ? '${auth.currentUser!.name} (${RolePermissions.label(auth.currentUser!.role)})'
                          : 'Guest',
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
                    ),
                  ),
                ),
              );
            },
          ),
          if (context.watch<AuthProvider>().hasPermission(Permission.viewUsers))
            IconButton(
              icon: const Icon(Icons.people),
              onPressed: () => Navigator.pushNamed(context, '/users'),
              tooltip: 'User Management',
            ),
          IconButton(
            icon: const Icon(Icons.settings),
            onPressed: () => Navigator.pushNamed(context, '/settings'),
            tooltip: 'Settings',
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () async {
              await context.read<AuthProvider>().logout();
              if (context.mounted) {
                Navigator.pushReplacementNamed(context, '/splash');
              }
            },
          ),
        ],
      ),
      body: Column(
        children: [
          Consumer<ConnectivityService>(
            builder: (context, connectivity, _) {
              if (connectivity.isOnline) return const SizedBox.shrink();
              return Container(
                width: double.infinity,
                color: Colors.orange.shade100,
                padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
                child: Row(
                  children: [
                    Icon(Icons.cloud_off, color: Colors.orange.shade800, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'You are offline. Changes are saved locally and will sync when online.',
                        style: TextStyle(color: Colors.orange.shade800, fontSize: 13),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
          Expanded(
            child: Consumer2<CustomerProvider, InvoiceProvider>(
        builder: (context, customerProvider, invoiceProvider, child) {
          final auth = context.watch<AuthProvider>();
          final isCustomer = auth.currentRole == UserRole.customer;

          // For customer role, show only their own data.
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

          final customers = isCustomer
              ? (selfCustomer != null ? [selfCustomer] : <Customer>[])
              : customerProvider.customers;
          final invoices = isCustomer && selfCustomer != null
              ? invoiceProvider.invoices
                  .where((inv) => inv.customerId == selfCustomer!.id)
                  .toList()
              : invoiceProvider.invoices;
          final overdue = invoices.where((inv) => inv.isOverdue).toList();
          final unpaidInvoices = invoices.where(
            (inv) => inv.status != InvoiceStatus.paid &&
                inv.status != InvoiceStatus.cancelled,
          );
          final outstandingBalance = unpaidInvoices.fold(
            0.0,
            (sum, inv) => sum + invoiceProvider.getOutstandingBalance(inv.id),
          );

          // Surface load errors so the user can see why data is empty.
          final loadError = customerProvider.error ?? invoiceProvider.error;
          return RefreshIndicator(
            onRefresh: () async {
              await Future.wait([
                customerProvider.refresh(),
                invoiceProvider.refresh(),
              ]);
            },
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (loadError != null)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      margin: const EdgeInsets.only(bottom: 12),
                      color: Colors.red.shade100,
                      child: Text(
                        'Load error: $loadError',
                        style: TextStyle(color: Colors.red.shade900),
                      ),
                    ),
                  Text(
                    'Welcome back',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Here is your credit billing overview.',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Colors.grey.shade600,
                        ),
                  ),
                  const SizedBox(height: 24),

                  Row(
                    children: [
                      Expanded(
                        child: _metricCard(
                          context,
                          title: 'Total Customers',
                          value: customers.length.toString(),
                          subtitle: 'Active accounts',
                          icon: Icons.people,
                          color: Colors.indigo,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _metricCard(
                          context,
                          title: 'Outstanding Balance',
                          value: NumberFormat.currency(
                            locale: 'en_US',
                            symbol: '\$',
                          ).format(outstandingBalance),
                          subtitle: 'Unpaid invoices',
                          icon: Icons.attach_money,
                          color: Colors.orange,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _metricCard(
                          context,
                          title: 'Total Invoices',
                          value: invoices.length.toString(),
                          subtitle: 'All statuses',
                          icon: Icons.receipt,
                          color: Colors.green,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _metricCard(
                          context,
                          title: 'Overdue',
                          value: overdue.length.toString(),
                          subtitle: 'Needs attention',
                          icon: Icons.warning,
                          color: overdue.isEmpty ? Colors.green : Colors.red,
                        ),
                      ),
                    ],
                  ),

                  if (context.watch<AuthProvider>().hasPermission(Permission.createCustomer) ||
                      context.watch<AuthProvider>().hasPermission(Permission.createInvoice)) ...[
                    Text(
                      'Quick Actions',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (context.watch<AuthProvider>().hasPermission(Permission.createCustomer) ||
                      context.watch<AuthProvider>().hasPermission(Permission.createInvoice)) ...[
                    Row(
                      children: [
                        if (context.watch<AuthProvider>().hasPermission(Permission.createCustomer))
                          Expanded(
                            child: _actionButton(
                              context,
                              label: 'Add Customer',
                              icon: Icons.person_add,
                              onTap: () => Navigator.pushNamed(context, '/customer-form/new'),
                              color: Colors.indigo,
                            ),
                          ),
                        if (context.watch<AuthProvider>().hasPermission(Permission.createCustomer))
                          const SizedBox(width: 12),
                        if (context.watch<AuthProvider>().hasPermission(Permission.createInvoice))
                          Expanded(
                            child: _actionButton(
                              context,
                              label: 'Create Invoice',
                              icon: Icons.add,
                              onTap: () => Navigator.pushNamed(context, '/create-invoice'),
                              color: Colors.green,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (context.watch<AuthProvider>().hasPermission(Permission.viewCustomers) ||
                      context.watch<AuthProvider>().hasPermission(Permission.recordPayment)) ...[
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        if (context.watch<AuthProvider>().hasPermission(Permission.viewCustomers))
                          Expanded(
                            child: _actionButton(
                              context,
                              label: 'View Customers',
                          icon: Icons.list,
                          onTap: () => Navigator.pushNamed(context, '/customers'),
                          color: Colors.blueGrey,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _actionButton(
                          context,
                          label: 'Record Payment',
                          icon: Icons.payment,
                          onTap: () => Navigator.pushNamed(context, '/payment'),
                          color: Colors.purple,
                        ),
                      ),
                    ],
                  ),
                  ],
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _actionButton(
                          context,
                          label: 'Reminders',
                          icon: Icons.notifications_active,
                          onTap: () => Navigator.pushNamed(context, '/reminders'),
                          color: Colors.orange,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _actionButton(
                          context,
                          label: 'Payment History',
                          icon: Icons.history,
                          onTap: () => Navigator.pushNamed(context, '/payment-history'),
                          color: Colors.teal,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      if (context.watch<AuthProvider>().hasPermission(Permission.viewInventory)) ...[
                        Expanded(
                          child: _actionButton(
                            context,
                            label: 'Inventory',
                            icon: Icons.inventory_2,
                            onTap: () => Navigator.pushNamed(context, '/inventory'),
                            color: Colors.brown.shade600,
                          ),
                        ),
                        const SizedBox(width: 12),
                      ],
                      if (context.watch<AuthProvider>().currentRole == UserRole.customer)
                        Expanded(
                          child: _actionButton(
                            context,
                            label: 'My Purchases',
                            icon: Icons.shopping_bag,
                            onTap: () => Navigator.pushNamed(context, '/my-purchases'),
                            color: Colors.teal,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _actionButton(
                          context,
                          label: 'Reports',
                          icon: Icons.analytics,
                          onTap: () => Navigator.pushNamed(context, '/reports'),
                          color: Colors.indigo.shade700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _actionButton(
                          context,
                          label: 'Sync Status',
                          icon: Icons.sync,
                          onTap: () => Navigator.pushNamed(context, '/sync'),
                          color: Colors.teal.shade700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _actionButton(
                          context,
                          label: 'Integrations',
                          icon: Icons.extension,
                          onTap: () => Navigator.pushNamed(context, '/integrations'),
                          color: Colors.deepPurple,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _actionButton(
                          context,
                          label: 'Security',
                          icon: Icons.security,
                          onTap: () => Navigator.pushNamed(context, '/security'),
                          color: Colors.red.shade700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 28),

                  if (invoices.isNotEmpty) ...[
                    Text(
                      'Recent Invoices',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                    ),
                    const SizedBox(height: 12),
                    ...invoices.take(5).map((invoice) => _invoiceListItem(
                      context,
                      invoice,
                      customerProvider.getCustomerById(invoice.customerId),
                    )),
                    const SizedBox(height: 12),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: () => Navigator.pushNamed(context, '/invoices'),
                        child: const Text('View All'),
                      ),
                    ),
                  ] else ...[
                    const SizedBox(height: 40),
                    Center(
                      child: Column(
                        children: [
                          Icon(
                            Icons.inbox,
                            size: 64,
                            color: Colors.grey.shade300,
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'No invoices yet',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Create your first invoice to get started.',
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                  color: Colors.grey.shade600,
                                ),
                          ),
                          const SizedBox(height: 24),
                          ElevatedButton.icon(
                            onPressed: () => Navigator.pushNamed(context, '/create-invoice'),
                            icon: const Icon(Icons.add),
                            label: const Text('Create Invoice'),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
        ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => Navigator.pushNamed(context, '/create-invoice'),
        child: const Icon(Icons.add),
      ),
    );
  }

  Widget _metricCard(
    BuildContext context, {
    required String title,
    required String value,
    required String subtitle,
    required IconData icon,
    required Color color,
  }) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: color, size: 24),
                const Spacer(),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              value,
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: 4),
            Text(
              title,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
            ),
            Text(
              subtitle,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Colors.grey.shade600,
                  ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _actionButton(
    BuildContext context, {
    required String label,
    required IconData icon,
    required VoidCallback onTap,
    required Color color,
  }) {
    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Icon(icon, color: color, size: 32),
              const SizedBox(height: 12),
              Text(
                label,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: color,
                    ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _invoiceListItem(
    BuildContext context,
    Invoice invoice,
    Customer? customer,
  ) {
    final isOverdue = invoice.isOverdue;
    final customerName = customer?.name ?? 'Unknown Customer';

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: isOverdue ? Colors.red.shade100 : Colors.indigo.shade100,
          child: Text(
            invoice.id.substring(0, 4).toUpperCase(),
            style: TextStyle(
              color: isOverdue ? Colors.red.shade700 : Colors.indigo.shade700,
              fontWeight: FontWeight.bold,
              fontSize: 12,
            ),
          ),
        ),
        title: Text(
          'Invoice #${invoice.id.substring(0, 8)}',
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 4),
            Text(customerName),
            const SizedBox(height: 4),
            Text(
              'Due: ${DateFormat('MMM dd, yyyy').format(invoice.dueDate)}',
              style: TextStyle(
                color: isOverdue ? Colors.red.shade700 : Colors.grey.shade600,
                fontWeight: isOverdue ? FontWeight.w600 : FontWeight.normal,
              ),
            ),
            Text(
              'Balance: ${NumberFormat.currency(locale: 'en_US', symbol: '\$').format(Provider.of<InvoiceProvider>(context, listen: false).getOutstandingBalance(invoice.id))}',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Provider.of<InvoiceProvider>(context, listen: false).getOutstandingBalance(invoice.id) > 0
                    ? Colors.red.shade700
                    : Colors.green.shade700,
              ),
            ),
          ],
        ),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              '\$${invoice.total.toStringAsFixed(2)}',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: _statusColor(invoice.status).withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                invoice.status.name.toUpperCase(),
                style: TextStyle(
                  color: _statusColor(invoice.status),
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
        onTap: () => Navigator.pushNamed(
          context,
          '/invoice-detail',
          arguments: invoice.id,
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
