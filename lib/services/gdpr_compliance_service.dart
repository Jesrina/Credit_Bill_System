import 'dart:convert';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import '../models/customer.dart';
import '../models/invoice.dart';
import '../models/payment.dart';

/// Provides GDPR compliance features: data export, data deletion, consent management.
class GdprComplianceService {
  /// Exports all data for a specific customer as JSON (Right to Portability).
  static Map<String, dynamic> exportCustomerData({
    required Customer customer,
    required List<Invoice> invoices,
    required List<Payment> payments,
  }) {
    final customerInvoices = invoices.where((inv) => inv.customerId == customer.id).toList();
    final customerPayments = payments.where((p) => p.customerId == customer.id).toList();

    return {
      'exportDate': DateTime.now().toIso8601String(),
      'customer': customer.toJson(),
      'invoices': customerInvoices.map((inv) => inv.toJson()).toList(),
      'payments': customerPayments.map((p) => p.toJson()).toList(),
      'summary': {
        'totalInvoices': customerInvoices.length,
        'totalPayments': customerPayments.length,
        'totalPaid': customerPayments.fold(0.0, (sum, p) => sum + p.amount),
      },
    };
  }

  /// Exports all system data as JSON.
  static Map<String, dynamic> exportAllData({
    required List<Customer> customers,
    required List<Invoice> invoices,
    required List<Payment> payments,
  }) {
    return {
      'exportDate': DateTime.now().toIso8601String(),
      'version': '1.0',
      'customers': customers.map((c) => c.toJson()).toList(),
      'invoices': invoices.map((inv) => inv.toJson()).toList(),
      'payments': payments.map((p) => p.toJson()).toList(),
      'summary': {
        'totalCustomers': customers.length,
        'totalInvoices': invoices.length,
        'totalPayments': payments.length,
      },
    };
  }

  /// Saves exported data to a file.
  static Future<String> saveExportToFile(Map<String, dynamic> data, String filename) async {
    final dir = await getApplicationDocumentsDirectory();
    final file = File('${dir.path}/$filename');
    await file.writeAsString(const JsonEncoder.withIndent('  ').convert(data));
    return file.path;
  }

  /// Generates a deletion summary for a customer (Right to be Forgotten).
  /// Returns the list of records that would be deleted.
  static Map<String, dynamic> getDeletionSummary({
    required Customer customer,
    required List<Invoice> invoices,
    required List<Payment> payments,
  }) {
    final customerInvoices = invoices.where((inv) => inv.customerId == customer.id).toList();
    final customerPayments = payments.where((p) => p.customerId == customer.id).toList();

    return {
      'customer': customer.name,
      'recordsToDelete': {
        'customer': 1,
        'invoices': customerInvoices.length,
        'billItems': customerInvoices.fold(0, (sum, inv) => sum + inv.items.length),
        'payments': customerPayments.length,
      },
      'totalRecords': 1 + customerInvoices.length + customerPayments.length,
    };
  }

  /// Consent types for GDPR.
  static const List<String> consentTypes = [
    'data_processing',
    'marketing',
    'analytics',
    'third_party_sharing',
  ];
}