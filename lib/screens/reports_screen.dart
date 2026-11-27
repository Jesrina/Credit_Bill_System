import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import '../providers/customer_provider.dart';
import '../providers/invoice_provider.dart';
import '../providers/auth_provider.dart';
import '../models/role.dart';
import '../models/customer.dart';
import '../models/invoice.dart';
import '../models/payment.dart';
import '../services/reporting_service.dart';
import '../extensions/provider_extensions.dart';
import 'package:provider/provider.dart';

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  bool _isExporting = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Reports & Analytics'),
        actions: [
          IconButton(
            icon: _isExporting
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.download),
            tooltip: 'Export CSV',
            onPressed: _isExporting ? null : _exportCsv,
          ),
        ],
      ),
      body: Consumer2<CustomerProvider, InvoiceProvider>(
        builder: (context, customerProvider, invoiceProvider, child) {
          if (!customerProvider.isInitialized || !invoiceProvider.isInitialized) {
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

          final customers = isCustomer && selfCustomer != null
              ? [selfCustomer]
              : customerProvider.customers;
          final invoices = isCustomer && selfCustomer != null
              ? invoiceProvider.invoices.where((inv) => inv.customerId == selfCustomer!.id).toList()
              : invoiceProvider.invoices;
          final allPayments = <Payment>[];
          for (final inv in invoices) {
            allPayments.addAll(invoiceProvider.getPaymentsForInvoice(inv.id));
          }

          final outstanding = ReportingService.totalOutstanding(invoices);
          final collected = ReportingService.totalCollected(allPayments);
          final totalInvoiced = invoices.fold<double>(0.0, (s, i) => s + i.total);
          final collectionRate = ReportingService.collectionRate(invoices, allPayments);
          final overdueCount = ReportingService.overdueCount(invoices);
          final overdueAmt = ReportingService.overdueAmount(invoices);
          final avgInvoice = ReportingService.averageInvoiceValue(invoices);

          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Summary cards
                _buildSummarySection(outstanding, collected, totalInvoiced, collectionRate, overdueCount, overdueAmt, avgInvoice, customers.length, invoices.length),
                const SizedBox(height: 24),

                // Invoice status pie chart
                _buildSectionTitle('Invoice Status Breakdown'),
                const SizedBox(height: 8),
                _buildStatusPieChart(invoices),
                const SizedBox(height: 24),

                // Payment method bar chart
                _buildSectionTitle('Payment Methods'),
                const SizedBox(height: 8),
                _buildPaymentMethodChart(allPayments),
                const SizedBox(height: 24),

                // Monthly revenue trend
                _buildSectionTitle('Monthly Revenue Trend'),
                const SizedBox(height: 8),
                _buildRevenueLineChart(invoices),
                const SizedBox(height: 24),

                // Top customers by outstanding
                _buildSectionTitle('Top Customers by Outstanding Balance'),
                const SizedBox(height: 8),
                _buildTopCustomersList(customers, invoices, allPayments),
                const SizedBox(height: 24),

                // Credit risk analysis
                _buildSectionTitle('Credit Risk Analysis'),
                const SizedBox(height: 8),
                _buildCreditRiskList(customers, invoices, allPayments),
                const SizedBox(height: 24),

                // Payment probability
                _buildSectionTitle('Payment Probability (Unpaid Invoices)'),
                const SizedBox(height: 8),
                _buildPaymentProbabilityList(invoices, customers, invoiceProvider),
                const SizedBox(height: 24),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _exportCsv() async {
    setState(() => _isExporting = true);
    try {
      final auth = context.read<AuthProvider>();
      final customerProvider = context.customerProvider;
      final invoiceProvider = context.invoiceProvider;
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
      final customers = isCustomer && selfCustomer != null
          ? [selfCustomer]
          : customerProvider.customers;
      final invoices = isCustomer && selfCustomer != null
          ? invoiceProvider.invoices.where((inv) => inv.customerId == selfCustomer!.id).toList()
          : invoiceProvider.invoices;
      final allPayments = <Payment>[];
      for (final inv in invoices) {
        allPayments.addAll(invoiceProvider.getPaymentsForInvoice(inv.id));
      }

      final csv = ReportingService.exportToCsv(
        customers: customers,
        invoices: invoices,
        payments: allPayments,
      );

      final dir = await getApplicationDocumentsDirectory();
      final file = File('${dir.path}/credit_bill_report_${DateTime.now().millisecondsSinceEpoch}.csv');
      await file.writeAsString(csv);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('CSV exported to: ${file.path}'),
            backgroundColor: Colors.green,
            duration: const Duration(seconds: 4),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Export failed: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  Widget _buildSummarySection(double outstanding, double collected, double totalInvoiced, double collectionRate, int overdueCount, double overdueAmt, double avgInvoice, int customerCount, int invoiceCount) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(child: _metricCard('Total Customers', customerCount.toString(), Icons.people, Colors.indigo)),
            const SizedBox(width: 8),
            Expanded(child: _metricCard('Total Invoices', invoiceCount.toString(), Icons.receipt, Colors.green)),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(child: _metricCard('Total Invested', '\$${totalInvoiced.toStringAsFixed(0)}', Icons.account_balance_wallet, Colors.purple)),
            const SizedBox(width: 8),
            Expanded(child: _metricCard('Amount Paid', '\$${collected.toStringAsFixed(0)}', Icons.check_circle, Colors.green)),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(child: _metricCard('Remaining Balance', '\$${outstanding.toStringAsFixed(0)}', Icons.pending, Colors.orange)),
            const SizedBox(width: 8),
            Expanded(child: _metricCard('Collection Rate', '${collectionRate.toStringAsFixed(1)}%', Icons.trending_up, Colors.blue)),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(child: _metricCard('Avg Invoice', '\$${avgInvoice.toStringAsFixed(0)}', Icons.receipt_long, Colors.purple)),
            const SizedBox(width: 8),
            Expanded(child: _metricCard('Overdue Amt', '\$${overdueAmt.toStringAsFixed(0)}', Icons.money_off, Colors.red.shade700)),
          ],
        ),
      ],
    );
  }

  Widget _metricCard(String title, String value, IconData icon, Color color) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: color, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              value,
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: color),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Text(
      title,
      style: Theme.of(context).textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.bold,
          ),
    );
  }

  Widget _buildStatusPieChart(List<Invoice> invoices) {
    final breakdown = ReportingService.invoiceStatusBreakdown(invoices);
    if (breakdown.isEmpty) {
      return _emptyChart('No invoice data');
    }

    final colors = {
      InvoiceStatus.draft: Colors.grey,
      InvoiceStatus.sent: Colors.blue,
      InvoiceStatus.paid: Colors.green,
      InvoiceStatus.overdue: Colors.red,
      InvoiceStatus.cancelled: Colors.grey.shade400,
    };

    return SizedBox(
      height: 200,
      child: Row(
        children: [
          Expanded(
            child: PieChart(
              PieChartData(
                sections: breakdown.entries.map((e) {
                  return PieChartSectionData(
                    value: e.value.toDouble(),
                    title: '${e.value}',
                    color: colors[e.key] ?? Colors.grey,
                    radius: 60,
                    titleStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white),
                  );
                }).toList(),
                centerSpaceRadius: 30,
                sectionsSpace: 2,
              ),
            ),
          ),
          const SizedBox(width: 16),
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: breakdown.entries.map((e) {
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  children: [
                    Container(
                      width: 12,
                      height: 12,
                      color: colors[e.key] ?? Colors.grey,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '${e.key.name}: ${e.value}',
                      style: const TextStyle(fontSize: 12),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildPaymentMethodChart(List<Payment> payments) {
    final breakdown = ReportingService.paymentMethodBreakdown(payments);
    if (breakdown.isEmpty) {
      return _emptyChart('No payment data');
    }

    final colors = [Colors.blue, Colors.green, Colors.orange, Colors.purple];
    final entries = breakdown.entries.toList();

    return SizedBox(
      height: 200,
      child: BarChart(
        BarChartData(
          alignment: BarChartAlignment.spaceAround,
          maxY: breakdown.values.fold(0.0, (a, b) => a > b ? a : b) * 1.2,
          barGroups: entries.asMap().entries.map((e) {
            return BarChartGroupData(
              x: e.key,
              barRods: [
                BarChartRodData(
                  toY: e.value.value,
                  color: colors[e.key % colors.length],
                  width: 24,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                ),
              ],
            );
          }).toList(),
          titlesData: FlTitlesData(
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                getTitlesWidget: (value, meta) {
                  final idx = value.toInt();
                  if (idx < 0 || idx >= entries.length) return const SizedBox();
                  return Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      entries[idx].key.name,
                      style: const TextStyle(fontSize: 10),
                    ),
                  );
                },
              ),
            ),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 40,
                getTitlesWidget: (value, meta) {
                  return Text('\$${value.toInt()}', style: const TextStyle(fontSize: 9));
                },
              ),
            ),
            topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          ),
          gridData: const FlGridData(show: true, drawVerticalLine: false),
          borderData: FlBorderData(show: false),
        ),
      ),
    );
  }

  Widget _buildRevenueLineChart(List<Invoice> invoices) {
    final trend = ReportingService.monthlyRevenueTrend(invoices);
    if (trend.isEmpty) {
      return _emptyChart('No revenue data');
    }

    final entries = trend.entries.toList();
    final spots = entries.asMap().entries.map((e) {
      return FlSpot(e.key.toDouble(), e.value.value);
    }).toList();

    final maxY = trend.values.fold(0.0, (a, b) => a > b ? a : b) * 1.2;

    return SizedBox(
      height: 200,
      child: LineChart(
        LineChartData(
          gridData: const FlGridData(show: true, drawVerticalLine: false),
          titlesData: FlTitlesData(
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                getTitlesWidget: (value, meta) {
                  final idx = value.toInt();
                  if (idx < 0 || idx >= entries.length) return const SizedBox();
                  return Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      entries[idx].key.split(' ').first,
                      style: const TextStyle(fontSize: 9),
                    ),
                  );
                },
              ),
            ),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 40,
                getTitlesWidget: (value, meta) {
                  return Text('\$${value.toInt()}', style: const TextStyle(fontSize: 9));
                },
              ),
            ),
            topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          ),
          borderData: FlBorderData(show: false),
          minY: 0,
          maxY: maxY > 0 ? maxY : 100,
          lineBarsData: [
            LineChartBarData(
              spots: spots,
              isCurved: true,
              color: Colors.indigo,
              barWidth: 3,
              dotData: const FlDotData(show: true),
              belowBarData: BarAreaData(
                show: true,
                color: Colors.indigo.withValues(alpha: 0.1),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopCustomersList(List<Customer> customers, List<Invoice> invoices, List<Payment> allPayments) {
    final top = ReportingService.topCustomersByOutstanding(customers, invoices, allPayments);
    final filtered = top.where((e) => e.value > 0).take(5).toList();

    if (filtered.isEmpty) {
      return _emptyChart('No outstanding balances');
    }

    return Column(
      children: filtered.map((entry) {
        final customer = entry.key;
        final outstanding = entry.value;
        return Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: Colors.orange.shade100,
              child: Text(
                customer.name.isNotEmpty ? customer.name[0].toUpperCase() : '?',
                style: TextStyle(color: Colors.orange.shade700, fontWeight: FontWeight.bold),
              ),
            ),
            title: Text(customer.name, style: const TextStyle(fontWeight: FontWeight.w600)),
            subtitle: Text('Credit Limit: \$${customer.creditLimit.toStringAsFixed(0)}'),
            trailing: Text(
              '\$${outstanding.toStringAsFixed(2)}',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: outstanding > customer.creditLimit * 0.8 ? Colors.red : Colors.orange,
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildCreditRiskList(List<Customer> customers, List<Invoice> invoices, List<Payment> allPayments) {
    final risks = customers.map((c) {
      final risk = ReportingService.predictCreditRisk(c, invoices, allPayments);
      return MapEntry(c, risk);
    }).toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    if (risks.isEmpty) {
      return _emptyChart('No customer data');
    }

    return Column(
      children: risks.take(5).map((entry) {
        final customer = entry.key;
        final risk = entry.value;
        final riskColor = risk >= 70
            ? Colors.red
            : risk >= 40
                ? Colors.orange
                : Colors.green;
        final riskLabel = risk >= 70
            ? 'High'
            : risk >= 40
                ? 'Medium'
                : 'Low';

        return Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: riskColor.withValues(alpha: 0.1),
              child: Text(
                risk.toStringAsFixed(0),
                style: TextStyle(color: riskColor, fontWeight: FontWeight.bold, fontSize: 12),
              ),
            ),
            title: Text(customer.name, style: const TextStyle(fontWeight: FontWeight.w600)),
            subtitle: Text('Credit Score: ${customer.creditScore.toInt()}'),
            trailing: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: riskColor.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                riskLabel,
                style: TextStyle(color: riskColor, fontWeight: FontWeight.bold, fontSize: 12),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildPaymentProbabilityList(List<Invoice> invoices, List<Customer> customers, InvoiceProvider invoiceProvider) {
    final unpaid = invoices.where((inv) => inv.status != InvoiceStatus.paid && inv.status != InvoiceStatus.cancelled).toList();
    if (unpaid.isEmpty) {
      return _emptyChart('No unpaid invoices');
    }

    return Column(
      children: unpaid.take(5).map((inv) {
        final customer = customers.where((c) => c.id == inv.customerId).firstOrNull;
        final probability = ReportingService.predictPaymentProbability(inv, customer);
        final probColor = probability >= 70
            ? Colors.green
            : probability >= 40
                ? Colors.orange
                : Colors.red;

        return Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: probColor.withValues(alpha: 0.1),
              child: Text(
                '${probability.toStringAsFixed(0)}%',
                style: TextStyle(color: probColor, fontWeight: FontWeight.bold, fontSize: 11),
              ),
            ),
            title: Text('Invoice #${inv.id.substring(0, 8).toUpperCase()}', style: const TextStyle(fontWeight: FontWeight.w600)),
            subtitle: Text(customer?.name ?? 'Unknown'),
            trailing: Text(
              '\$${inv.total.toStringAsFixed(2)}',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _emptyChart(String message) {
    return Container(
      height: 100,
      alignment: Alignment.center,
      child: Text(
        message,
        style: TextStyle(color: Colors.grey.shade500, fontSize: 14),
      ),
    );
  }
}