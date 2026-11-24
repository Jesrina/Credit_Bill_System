import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/customer.dart';
import '../models/invoice.dart';
import '../models/bill_item.dart';
import '../models/payment.dart';
import 'app_config.dart';

/// API exceptions thrown by [ApiService].
class ApiException implements Exception {
  final String message;
  final int? statusCode;
  ApiException(this.message, [this.statusCode]);

  @override
  String toString() => 'ApiException(statusCode: $statusCode, message: $message)';
}

/// Central HTTP service for calling the Credit Bill backend API.
///
/// All endpoints are prefixed with [AppConfig.apiBaseUrl]/api.
class ApiService {
  static String get _base => '${AppConfig.apiBaseUrl}/api';

  final http.Client _client;

  ApiService({http.Client? client}) : _client = client ?? http.Client();

  /// Helper: build a URI from a path.
  Uri _uri(String path) => Uri.parse('$_base$path');

  /// Helper: decode response body or throw [ApiException].
  dynamic _handleResponse(http.Response response) {
    if (response.statusCode >= 200 && response.statusCode < 300) {
      final body = response.body;
      if (body.isEmpty) return null;
      return jsonDecode(body);
    }

    String message = 'Request failed with status ${response.statusCode}';
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map && decoded['error'] is String) {
        message = decoded['error'];
      }
    } catch (_) {
      // ignore parse errors, use default message
    }
    throw ApiException(message, response.statusCode);
  }

  // ==================== CUSTOMERS ====================

  Future<List<Customer>> getCustomers() async {
    final res = await _client.get(_uri('/customers'));
    final data = _handleResponse(res) as List;
    return data.map((e) => Customer.fromJson(e)).toList();
  }

  Future<Customer> getCustomer(String id) async {
    final res = await _client.get(_uri('/customers/$id'));
    final data = _handleResponse(res) as Map<String, dynamic>;
    return Customer.fromJson(data);
  }

  Future<Customer> createCustomer(Customer customer) async {
    final body = customer.toJson()
      ..remove('id')
      ..remove('createdAt');
    final res = await _client.post(
      _uri('/customers'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(body),
    );
    final data = _handleResponse(res) as Map<String, dynamic>;
    return Customer.fromJson(data);
  }

  Future<Customer> updateCustomer(Customer customer) async {
    final body = customer.toJson()
      ..remove('id')
      ..remove('createdAt');
    final res = await _client.put(
      _uri('/customers/${customer.id}'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(body),
    );
    final data = _handleResponse(res) as Map<String, dynamic>;
    return Customer.fromJson(data);
  }

  Future<void> deactivateCustomer(String id) async {
    final res = await _client.delete(_uri('/customers/$id'));
    _handleResponse(res);
  }

  Future<double> getCustomerOutstandingBalance(String customerId) async {
    final res = await _client.get(
      _uri('/customers/$customerId/outstanding-balance'),
    );
    final data = _handleResponse(res) as Map<String, dynamic>;
    return (data['outstandingBalance'] as num).toDouble();
  }

  // ==================== INVOICES ====================

  Future<List<Invoice>> getInvoices() async {
    final res = await _client.get(_uri('/invoices'));
    final data = _handleResponse(res) as List;
    return data.map((e) => _invoiceFromJson(e)).toList();
  }

  /// Returns the bill items for a given invoice.
  Future<List<BillItem>> getBillItemsForInvoice(String invoiceId) async {
    final res = await _client.get(_uri('/invoices/$invoiceId/items'));
    final data = _handleResponse(res) as List;
    return data.map((e) => BillItem.fromJson(e)).toList();
  }

  Future<List<Invoice>> getInvoicesForCustomer(String customerId) async {
    final res = await _client.get(_uri('/invoices/customer/$customerId'));
    final data = _handleResponse(res) as List;
    return data.map((e) => _invoiceFromJson(e)).toList();
  }

  Future<Invoice> getInvoice(String id) async {
    final res = await _client.get(_uri('/invoices/$id'));
    final data = _handleResponse(res) as Map<String, dynamic>;
    return _invoiceFromJson(data);
  }

  Future<Invoice> createInvoice(Invoice invoice) async {
    final body = {
      'customerId': invoice.customerId,
      'items': invoice.items.map((item) => {
        'productName': item.productName,
        'quantity': item.quantity,
        'unitPrice': item.unitPrice,
      }).toList(),
      'taxRate': invoice.taxRate,
      'dueDate': invoice.dueDate.toIso8601String(),
      'paymentTerms': invoice.paymentTerms,
      'status': invoice.status.name,
      'notes': invoice.notes,
    };

    final res = await _client.post(
      _uri('/invoices'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(body),
    );
    final data = _handleResponse(res) as Map<String, dynamic>;
    return _invoiceFromJson(data);
  }

  Future<void> updateInvoiceStatus(String invoiceId, String status) async {
    final res = await _client.patch(
      _uri('/invoices/$invoiceId/status'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'status': status}),
    );
    _handleResponse(res);
  }

  Future<void> deleteInvoice(String id) async {
    final res = await _client.delete(_uri('/invoices/$id'));
    _handleResponse(res);
  }

  // ==================== PAYMENTS ====================

  Future<List<Payment>> getPaymentsForInvoice(String invoiceId) async {
    final res = await _client.get(_uri('/invoices/$invoiceId/payments'));
    final data = _handleResponse(res) as List;
    return data.map((e) => Payment.fromJson(e)).toList();
  }

  Future<Payment> recordPayment({
    required String invoiceId,
    required String customerId,
    required double amount,
    required String method,
    String? referenceNumber,
    String? notes,
  }) async {
    final res = await _client.post(
      _uri('/payments'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'invoiceId': invoiceId,
        'customerId': customerId,
        'amount': amount,
        'method': method,
        'referenceNumber': referenceNumber,
        'notes': notes,
      }),
    );
    final data = _handleResponse(res) as Map<String, dynamic>;
    return Payment.fromJson(data);
  }

  // ==================== DASHBOARD ====================

  Future<Map<String, dynamic>> getDashboardStats() async {
    final res = await _client.get(_uri('/dashboard/stats'));
    return _handleResponse(res) as Map<String, dynamic>;
  }

  /// Closes the underlying HTTP client.
  void dispose() {
    _client.close();
  }

  // -------------------------------------------------------------------------
  // Internal helpers
  // -------------------------------------------------------------------------

  Invoice _invoiceFromJson(Map<String, dynamic> json) {
    final items = (json['items'] as List<dynamic>?)
            ?.map((e) => BillItem.fromJson(e as Map<String, dynamic>))
            .toList() ??
        [];

    return Invoice(
      id: json['id'] as String,
      customerId: json['customerId'] as String,
      items: items,
      taxRate: (json['taxRate'] as num).toDouble(),
      dueDate: DateTime.parse(json['dueDate'] as String),
      paymentTerms: json['paymentTerms'] as String? ?? 'Net 30',
      status: InvoiceStatus.values.firstWhere(
        (e) => e.name == json['status'],
        orElse: () => InvoiceStatus.sent,
      ),
      createdAt: DateTime.parse(json['createdAt'] as String),
      paidAt:
          json['paidAt'] != null ? DateTime.parse(json['paidAt']) : null,
      notes: json['notes'] as String?,
    );
  }
}
