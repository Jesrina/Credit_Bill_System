import 'package:intl/intl.dart';
import '../models/customer.dart';
import '../models/invoice.dart';
import '../models/payment.dart';

/// Aggregates data for credit reporting and analytics.
class ReportingService {
  /// Total outstanding balance across all unpaid invoices.
  static double totalOutstanding(List<Invoice> invoices) {
    return invoices
        .where((inv) => inv.status != InvoiceStatus.paid && inv.status != InvoiceStatus.cancelled)
        .fold(0.0, (sum, inv) => sum + inv.total);
  }

  /// Total amount collected (paid invoices + payments).
  static double totalCollected(List<Payment> payments) {
    return payments.fold(0.0, (sum, p) => sum + p.amount);
  }

  /// Collection rate as a percentage (collected / total invoiced).
  static double collectionRate(List<Invoice> invoices, List<Payment> payments) {
    final totalInvoiced = invoices.fold(0.0, (sum, inv) => sum + inv.total);
    if (totalInvoiced == 0) return 0.0;
    final collected = totalCollected(payments);
    return (collected / totalInvoiced * 100).clamp(0.0, 100.0);
  }

  /// Number of overdue invoices.
  static int overdueCount(List<Invoice> invoices) {
    return invoices.where((inv) => inv.isOverdue).length;
  }

  /// Total overdue amount.
  static double overdueAmount(List<Invoice> invoices) {
    return invoices
        .where((inv) => inv.isOverdue)
        .fold(0.0, (sum, inv) => sum + inv.total);
  }

  /// Average invoice value.
  static double averageInvoiceValue(List<Invoice> invoices) {
    if (invoices.isEmpty) return 0.0;
    return invoices.fold(0.0, (sum, inv) => sum + inv.total) / invoices.length;
  }

  /// Payment method breakdown: method -> total amount.
  static Map<PaymentMethod, double> paymentMethodBreakdown(List<Payment> payments) {
    final result = <PaymentMethod, double>{};
    for (final p in payments) {
      result[p.method] = (result[p.method] ?? 0.0) + p.amount;
    }
    return result;
  }

  /// Invoice status breakdown: status -> count.
  static Map<InvoiceStatus, int> invoiceStatusBreakdown(List<Invoice> invoices) {
    final result = <InvoiceStatus, int>{};
    for (final inv in invoices) {
      result[inv.status] = (result[inv.status] ?? 0) + 1;
    }
    return result;
  }

  /// Top customers by outstanding balance.
  static List<MapEntry<Customer, double>> topCustomersByOutstanding(
    List<Customer> customers,
    List<Invoice> invoices,
    List<Payment> allPayments,
  ) {
    final result = <Customer, double>{};
    for (final customer in customers) {
      final customerInvoices = invoices.where((inv) => inv.customerId == customer.id).toList();
      double outstanding = 0.0;
      for (final inv in customerInvoices) {
        if (inv.status == InvoiceStatus.paid || inv.status == InvoiceStatus.cancelled) continue;
        final payments = allPayments.where((p) => p.invoiceId == inv.id).toList();
        final paid = payments.fold(0.0, (sum, p) => sum + p.amount);
        outstanding += (inv.total - paid).clamp(0.0, double.infinity);
      }
      result[customer] = outstanding;
    }
    final sorted = result.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return sorted;
  }

  /// Monthly revenue trend: month label -> total invoiced.
  static Map<String, double> monthlyRevenueTrend(List<Invoice> invoices) {
    final result = <String, double>{};
    final dateFormat = DateFormat('MMM yyyy');
    for (final inv in invoices) {
      final key = dateFormat.format(inv.createdAt);
      result[key] = (result[key] ?? 0.0) + inv.total;
    }
    return result;
  }

  /// Monthly collection trend: month label -> total collected.
  static Map<String, double> monthlyCollectionTrend(List<Payment> payments) {
    final result = <String, double>{};
    final dateFormat = DateFormat('MMM yyyy');
    for (final p in payments) {
      final key = dateFormat.format(p.paymentDate);
      result[key] = (result[key] ?? 0.0) + p.amount;
    }
    return result;
  }

  /// Predictive analytics: credit risk score for a customer (0-100, higher = riskier).
  static double predictCreditRisk(Customer customer, List<Invoice> invoices, List<Payment> payments) {
    final customerInvoices = invoices.where((inv) => inv.customerId == customer.id).toList();
    if (customerInvoices.isEmpty) return 30.0; // No history = moderate risk

    double risk = 0.0;

    // Factor 1: Overdue rate
    final overdueCount = customerInvoices.where((inv) => inv.isOverdue).length;
    final overdueRate = overdueCount / customerInvoices.length;
    risk += overdueRate * 40;

    // Factor 2: Payment timeliness (average days to pay)
    final paidInvoices = customerInvoices.where((inv) => inv.status == InvoiceStatus.paid).toList();
    if (paidInvoices.isNotEmpty) {
      double totalDays = 0;
      int count = 0;
      for (final inv in paidInvoices) {
        if (inv.paidAt != null) {
          totalDays += inv.paidAt!.difference(inv.createdAt).inDays;
          count++;
        }
      }
      if (count > 0) {
        final avgDays = totalDays / count;
        // If average payment takes > 30 days, increase risk
        if (avgDays > 30) {
          risk += ((avgDays - 30) / 30 * 20).clamp(0.0, 20.0);
        }
      }
    }

    // Factor 3: Utilization rate (outstanding / credit limit)
    final outstanding = customerInvoices
        .where((inv) => inv.status != InvoiceStatus.paid && inv.status != InvoiceStatus.cancelled)
        .fold(0.0, (sum, inv) => sum + inv.total);
    if (customer.creditLimit > 0) {
      final utilization = outstanding / customer.creditLimit;
      risk += (utilization * 30).clamp(0.0, 30.0);
    }

    // Factor 4: Credit score (inverse - lower score = higher risk)
    risk += (100 - customer.creditScore) * 0.1;

    return risk.clamp(0.0, 100.0);
  }

  /// Predicts the probability of payment (0-100%) for an invoice.
  static double predictPaymentProbability(Invoice invoice, Customer? customer) {
    if (invoice.status == InvoiceStatus.paid) return 100.0;
    if (invoice.status == InvoiceStatus.cancelled) return 0.0;

    double probability = 70.0; // Base probability

    // Adjust based on customer credit score
    if (customer != null) {
      probability += (customer.creditScore - 50) * 0.3;
    }

    // Adjust based on overdue status
    if (invoice.isOverdue) {
      final daysOverdue = DateTime.now().difference(invoice.dueDate).inDays;
      probability -= (daysOverdue * 2).clamp(0.0, 40.0);
    }

    // Adjust based on payment history (if invoice is partially paid)
    // (handled by caller if needed)

    return probability.clamp(0.0, 100.0);
  }

  /// Exports data as CSV string.
  static String exportToCsv({
    required List<Customer> customers,
    required List<Invoice> invoices,
    required List<Payment> payments,
  }) {
    final buffer = StringBuffer();

    // Customers section
    buffer.writeln('=== CUSTOMERS ===');
    buffer.writeln('ID,Name,Email,Phone,Credit Limit,Credit Score,Active');
    for (final c in customers) {
      buffer.writeln(
        '${c.id},${_escapeCsv(c.name)},${_escapeCsv(c.email)},${_escapeCsv(c.phone)},'
        '${c.creditLimit},${c.creditScore},${c.isActive}',
      );
    }

    buffer.writeln('');

    // Invoices section
    buffer.writeln('=== INVOICES ===');
    buffer.writeln('ID,Customer ID,Status,Total,Tax Rate,Due Date,Created At,Late Fee');
    for (final inv in invoices) {
      buffer.writeln(
        '${inv.id},${inv.customerId},${inv.status.name},${inv.total},'
        '${inv.taxRate},${inv.dueDate.toIso8601String().split('T').first},'
        '${inv.createdAt.toIso8601String().split('T').first},${inv.lateFee}',
      );
    }

    buffer.writeln('');

    // Payments section
    buffer.writeln('=== PAYMENTS ===');
    buffer.writeln('ID,Invoice ID,Customer ID,Amount,Method,Date,Reference');
    for (final p in payments) {
      buffer.writeln(
        '${p.id},${p.invoiceId},${p.customerId},${p.amount},'
        '${p.method.name},${p.paymentDate.toIso8601String().split('T').first},'
        '${_escapeCsv(p.referenceNumber ?? '')}',
      );
    }

    return buffer.toString();
  }

  static String _escapeCsv(String value) {
    if (value.contains(',') || value.contains('"') || value.contains('\n')) {
      return '"${value.replaceAll('"', '""')}"';
    }
    return value;
  }
}