import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import '../models/invoice.dart';
import '../models/bill_item.dart';
import '../models/payment.dart';
import '../models/customer.dart';
import '../database_helper.dart';
import '../services/api_service.dart';

/// Manages invoices, bill items, and payment processing.
///
/// All data is persisted to the local SQLite database via [DatabaseHelper].
/// Invoices, items and payments are loaded into memory on init so all getters
/// and credit calculations remain synchronous for the UI.
class InvoiceProvider extends ChangeNotifier {
  final DatabaseHelper _db = DatabaseHelper.instance;
  final ApiService? _api = kIsWeb ? ApiService() : null;
  // Web uses the same local SQLite store as other platforms so the app
  // works offline without requiring the backend to be running.
  final bool _useBackend = false;
  final List<Invoice> _invoices = [];
  final Map<String, List<BillItem>> _itemsByInvoice = {};
  final Map<String, List<Payment>> _paymentsByInvoice = {};
  bool _isInitialized = false;
  String? _error;

  // Draft invoice being built by the user (local only until saved)
  final List<BillItem> _draftItems = [];
  double _draftTaxRate = 0.0;
  String? _draftCustomerId;
  DateTime? _draftDueDate;
  String _draftPaymentTerms = 'Net 30';
  String _draftNotes = '';

  InvoiceProvider() {
    _loadInvoices();
  }

  /// Returns all invoices sorted by creation date (newest first).
  List<Invoice> get invoices {
    final list = List<Invoice>.from(_invoices)
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return List.unmodifiable(list);
  }

  /// Returns invoices for a specific customer.
  List<Invoice> getInvoicesForCustomer(String customerId) {
    return _invoices
        .where((inv) => inv.customerId == customerId)
        .toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  /// Returns draft invoices (status == draft).
  List<Invoice> get draftInvoices =>
      _invoices.where((inv) => inv.status == InvoiceStatus.draft).toList();

  /// Returns overdue invoices.
  List<Invoice> get overdueInvoices =>
      _invoices.where((inv) => inv.isOverdue).toList();

  /// Returns paid invoices.
  List<Invoice> get paidInvoices =>
      _invoices.where((inv) => inv.status == InvoiceStatus.paid).toList();

  /// Returns any error message from the last operation.
  String? get error => _error;

  /// Whether the provider has finished loading.
  bool get isInitialized => _isInitialized;

  /// The draft items currently being built for a new invoice.
  List<BillItem> get draftItems => List.unmodifiable(_draftItems);

  /// The draft tax rate.
  double get draftTaxRate => _draftTaxRate;

  /// The draft customer ID.
  String? get draftCustomerId => _draftCustomerId;

  /// The draft due date.
  DateTime? get draftDueDate => _draftDueDate;

  /// The draft payment terms.
  String get draftPaymentTerms => _draftPaymentTerms;

  /// The draft notes.
  String get draftNotes => _draftNotes;

  /// Subtotal of draft items.
  double get draftSubtotal =>
      _draftItems.fold(0.0, (sum, item) => sum + item.lineTotal);

  /// Tax amount of draft invoice.
  double get draftTaxAmount => draftSubtotal * _draftTaxRate;

  /// Grand total of draft invoice.
  double get draftTotal => draftSubtotal + draftTaxAmount;

  /// Number of draft items.
  int get draftItemCount => _draftItems.length;

  Future<void> _loadInvoices() async {
    try {
      _invoices.clear();
      _itemsByInvoice.clear();
      _paymentsByInvoice.clear();

      List<Invoice> invoices;
      if (_useBackend && _api != null) {
        invoices = await _api.getInvoices();
      } else {
        invoices = await _db.getInvoices();

        // Auto-mark overdue invoices (local only)
        for (final inv in invoices) {
          if (inv.isOverdue && inv.status != InvoiceStatus.overdue) {
            try {
              await _db.updateInvoiceStatus(inv.id, 'overdue');
            } catch (_) {}
          }
        }
        invoices = await _db.getInvoices();
      }

      _invoices.addAll(invoices);

      // Load items and payments for each invoice in parallel
      await Future.wait(invoices.map((inv) async {
        try {
          List<BillItem> items;
          if (_useBackend && _api != null) {
            items = inv.items;
            if (items.isEmpty) {
              items = await _api.getBillItemsForInvoice(inv.id);
            }
          } else {
            items = await _db.getBillItemsForInvoice(inv.id);
          }
          _itemsByInvoice[inv.id] = items;
        } catch (_) {
          _itemsByInvoice[inv.id] = inv.items;
        }
        try {
          List<Payment> payments;
          if (_useBackend && _api != null) {
            payments = await _api.getPaymentsForInvoice(inv.id);
          } else {
            payments = await _db.getPaymentsForInvoice(inv.id);
          }
          _paymentsByInvoice[inv.id] = payments;
        } catch (_) {
          _paymentsByInvoice[inv.id] = [];
        }
      }));

      // Attach items to invoices
      for (final inv in _invoices) {
        final items = _itemsByInvoice[inv.id] ?? inv.items;
        final idx = _invoices.indexWhere((i) => i.id == inv.id);
        if (idx != -1) {
          _invoices[idx] = inv.copyWith(items: items);
        }
      }
    } catch (e) {
      _error = 'Failed to load invoices: $e';
      if (kDebugMode) {
        print('Failed to load invoices: $e');
      }
    } finally {
      _isInitialized = true;
      if (WidgetsBinding.instance.schedulerPhase ==
          SchedulerPhase.persistentCallbacks) {
        WidgetsBinding.instance.addPostFrameCallback((_) => notifyListeners());
      } else {
        notifyListeners();
      }
    }
  }

  /// Refreshes invoices, items and payments from the local SQLite database.
  Future<void> refresh() => _loadInvoices();

  /// Returns the bill items for a given invoice.
  List<BillItem> getItemsForInvoice(String invoiceId) {
    return List.unmodifiable(_itemsByInvoice[invoiceId] ?? []);
  }

  /// Returns all payments for a given invoice.
  List<Payment> getPaymentsForInvoice(String invoiceId) {
    return List.unmodifiable(_paymentsByInvoice[invoiceId] ?? []);
  }

  /// Returns the total amount paid for an invoice.
  double getTotalPaid(String invoiceId) {
    return (_paymentsByInvoice[invoiceId] ?? <Payment>[])
        .fold(0.0, (sum, p) => sum + p.amount);
  }

  /// Returns the outstanding balance for an invoice.
  double getOutstandingBalance(String invoiceId) {
    final invoice = _invoices.firstWhereOrNull((inv) => inv.id == invoiceId);
    if (invoice == null) return 0.0;
    return invoice.total - getTotalPaid(invoiceId);
  }

  /// Returns the total outstanding balance across all invoices for a customer.
  double getCustomerOutstandingBalance(String customerId) {
    double total = 0.0;
    for (final invoice in _invoices) {
      if (invoice.customerId == customerId &&
          invoice.status != InvoiceStatus.paid &&
          invoice.status != InvoiceStatus.cancelled) {
        total += getOutstandingBalance(invoice.id);
      }
    }
    return total;
  }

  /// Checks whether a customer can afford a new invoice amount given their
  /// credit limit and current outstanding balance.
  bool canCustomerAfford(Customer customer, double newAmount) {
    final outstanding = getCustomerOutstandingBalance(customer.id);
    final remaining = customer.creditLimit - outstanding;
    return newAmount <= remaining;
  }

  /// Calculates a late fee for an overdue invoice.
  ///
  /// [feeRate] is the percentage charged on the outstanding balance (e.g., 0.05 for 5%).
  double calculateLateFee(String invoiceId, double feeRate) {
    final invoice = _invoices.firstWhereOrNull((inv) => inv.id == invoiceId);
    if (invoice == null || !invoice.isOverdue) return 0.0;
    return getOutstandingBalance(invoice.id) * feeRate.clamp(0.0, 1.0);
  }

  /// Starts a new draft invoice for the given customer.
  void startDraftInvoice(String customerId,
      {DateTime? dueDate, String? paymentTerms}) {
    _draftItems.clear();
    _draftCustomerId = customerId;
    _draftDueDate = dueDate ?? DateTime.now().add(const Duration(days: 30));
    _draftPaymentTerms = paymentTerms ?? 'Net 30';
    _draftNotes = '';
    _error = null;
    notifyListeners();
  }

  /// Sets the draft customer ID without clearing draft items.
  void setDraftCustomerId(String customerId) {
    _draftCustomerId = customerId;
    _error = null;
    notifyListeners();
  }

  /// Adds a bill item to the draft invoice.
  void addDraftItem(BillItem item) {
    _draftItems.add(item);
    _error = null;
    notifyListeners();
  }

  /// Removes a bill item from the draft by ID.
  void removeDraftItem(String itemId) {
    _draftItems.removeWhere((item) => item.id == itemId);
    notifyListeners();
  }

  /// Updates a draft bill item by ID.
  void updateDraftItem(String itemId,
      {String? productName, int? quantity, double? unitPrice}) {
    final index = _draftItems.indexWhere((item) => item.id == itemId);
    if (index != -1) {
      _draftItems[index] = _draftItems[index].copyWith(
        productName: productName,
        quantity: quantity,
        unitPrice: unitPrice,
      );
      notifyListeners();
    }
  }

  /// Sets the draft tax rate (as decimal, e.g., 0.10 for 10%).
  void setDraftTaxRate(double rate) {
    _draftTaxRate = rate.clamp(0.0, 1.0);
    notifyListeners();
  }

  /// Sets the draft due date.
  void setDraftDueDate(DateTime date) {
    _draftDueDate = date;
    notifyListeners();
  }

  /// Sets the draft payment terms.
  void setDraftPaymentTerms(String terms) {
    _draftPaymentTerms = terms;
    notifyListeners();
  }

  /// Sets draft notes.
  void setDraftNotes(String notes) {
    _draftNotes = notes;
    notifyListeners();
  }

  /// Clears the current draft invoice.
  void clearDraft() {
    _draftItems.clear();
    _draftCustomerId = null;
    _draftDueDate = null;
    _draftTaxRate = 0.0;
    _draftPaymentTerms = 'Net 30';
    _draftNotes = '';
    _error = null;
    notifyListeners();
  }

  /// Validates the draft invoice before saving.
  String? _validateDraft() {
    if (_draftCustomerId == null || _draftCustomerId!.isEmpty) {
      return 'Please select a customer.';
    }
    if (_draftItems.isEmpty) {
      return 'Please add at least one item to the invoice.';
    }
    if (_draftDueDate == null) {
      return 'Please set a due date.';
    }
    return null;
  }

  /// Saves the draft invoice to the local SQLite database and converts it to
  /// the given status.
  ///
  /// Returns the created invoice, or null if validation failed.
  Future<Invoice?> saveDraft({InvoiceStatus status = InvoiceStatus.sent}) async {
    final validationError = _validateDraft();
    if (validationError != null) {
      _error = validationError;
      notifyListeners();
      return null;
    }

    final invoice = Invoice(
      customerId: _draftCustomerId!,
      items: List.unmodifiable(_draftItems),
      taxRate: _draftTaxRate,
      dueDate: _draftDueDate!,
      paymentTerms: _draftPaymentTerms,
      status: status,
      notes: _draftNotes.isEmpty ? null : _draftNotes,
    );

    try {
      Invoice saved = invoice;
      if (_useBackend && _api != null) {
        saved = await _api.createInvoice(invoice);
      } else {
        await _db.insertInvoice(invoice);
      }
      _invoices.add(saved);
      _invoices.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      _itemsByInvoice[saved.id] = saved.items.isNotEmpty ? saved.items.toList() : invoice.items.toList();
      _paymentsByInvoice[saved.id] = [];
      clearDraft();
      notifyListeners();
      return saved;
    } catch (e) {
      _error = 'Failed to save invoice: $e';
      if (kDebugMode) {
        print('Save invoice error: $e');
      }
      notifyListeners();
      return null;
    }
  }

  /// Updates the status of an existing invoice in the local SQLite database.
  Future<bool> updateInvoiceStatus(String invoiceId, InvoiceStatus newStatus) async {
    _error = null;

    try {
      if (_useBackend && _api != null) {
        await _api.updateInvoiceStatus(invoiceId, newStatus.name);
      } else {
        final paidAt = newStatus == InvoiceStatus.paid ? DateTime.now().toIso8601String() : null;
        await _db.updateInvoiceStatus(invoiceId, newStatus.name, paidAt: paidAt);
      }

      final index = _invoices.indexWhere((inv) => inv.id == invoiceId);
      if (index != -1) {
        _invoices[index] = _invoices[index].copyWith(
          status: newStatus,
          paidAt: newStatus == InvoiceStatus.paid ? DateTime.now() : null,
        );
      }
      notifyListeners();
      return true;
    } catch (e) {
      _error = 'Failed to update invoice status';
      if (kDebugMode) {
        print('Update invoice status error: $e');
      }
      notifyListeners();
      return false;
    }
  }

  /// Applies a late fee to an overdue invoice.
  ///
  /// Calculates the fee using [feeRate] (e.g., 0.05 for 5%) and updates
  /// the invoice's lateFee field. Returns the applied fee amount, or 0.0
  /// if the invoice is not overdue or not found.
  Future<double> applyLateFee(String invoiceId, {double feeRate = 0.05}) async {
    _error = null;
    try {
      final index = _invoices.indexWhere((inv) => inv.id == invoiceId);
      if (index == -1) return 0.0;

      final invoice = _invoices[index];
      if (!invoice.isOverdue) return 0.0;

      final fee = calculateLateFee(invoiceId, feeRate);
      if (fee <= 0) return 0.0;

      // Update in database
      final newLateFee = invoice.lateFee + fee;
      if (!_useBackend) {
        await _db.updateInvoiceLateFee(invoiceId, newLateFee);
      }

      final updated = invoice.copyWith(lateFee: newLateFee);
      _invoices[index] = updated;
      notifyListeners();
      return fee;
    } catch (e) {
      _error = 'Failed to apply late fee';
      if (kDebugMode) {
        print('Apply late fee error: $e');
      }
      notifyListeners();
      return 0.0;
    }
  }

  /// Deletes an invoice (only draft invoices can be deleted) from the local
  /// SQLite database.
  Future<bool> deleteInvoice(String invoiceId) async {
    _error = null;

    final invoice = _invoices.firstWhereOrNull((inv) => inv.id == invoiceId);
    if (invoice == null) {
      _error = 'Invoice not found.';
      notifyListeners();
      return false;
    }

    if (invoice.status != InvoiceStatus.draft) {
      _error = 'Only draft invoices can be deleted.';
      notifyListeners();
      return false;
    }

    try {
      if (_useBackend && _api != null) {
        await _api.deleteInvoice(invoiceId);
      } else {
        await _db.deleteInvoice(invoiceId);
      }
      _invoices.removeWhere((inv) => inv.id == invoiceId);
      _itemsByInvoice.remove(invoiceId);
      _paymentsByInvoice.remove(invoiceId);
      notifyListeners();
      return true;
    } catch (e) {
      _error = 'Failed to delete invoice';
      if (kDebugMode) {
        print('Delete invoice error: $e');
      }
      notifyListeners();
      return false;
    }
  }

  /// Records a payment to the local SQLite database.
  Future<Payment?> recordPayment({
    required String invoiceId,
    required String customerId,
    required double amount,
    required PaymentMethod method,
    String? referenceNumber,
    String? notes,
  }) async {
    _error = null;

    try {
      var payment = Payment(
        invoiceId: invoiceId,
        customerId: customerId,
        amount: amount,
        method: method,
        referenceNumber: referenceNumber,
        notes: notes,
      );

      if (_useBackend && _api != null) {
        final recorded = await _api.recordPayment(
          invoiceId: invoiceId,
          customerId: customerId,
          amount: amount,
          method: method.name,
          referenceNumber: referenceNumber,
          notes: notes,
        );
        // use recorded payment for cache
        payment = recorded;
      } else {
        await _db.insertPayment(payment);
      }

      // Update local cache
      _paymentsByInvoice.putIfAbsent(invoiceId, () => []);
      _paymentsByInvoice[invoiceId]!.add(payment);

      final invIndex = _invoices.indexWhere((inv) => inv.id == invoiceId);
      if (invIndex != -1) {
        final totalPaid = getTotalPaid(invoiceId);
        if (totalPaid >= _invoices[invIndex].total) {
          if (!_useBackend) {
            await _db.updateInvoiceStatus(
              invoiceId,
              InvoiceStatus.paid.name,
              paidAt: DateTime.now().toIso8601String(),
            );
          }
          _invoices[invIndex] = _invoices[invIndex].copyWith(
            status: InvoiceStatus.paid,
            paidAt: DateTime.now(),
          );
        }
      }

      notifyListeners();
      return payment;
    } catch (e) {
      _error = 'Failed to record payment';
      if (kDebugMode) {
        print('Record payment error: $e');
      }
      notifyListeners();
      return null;
    }
  }

  /// Clears all invoices (useful for testing/reset).
  Future<void> clearAll() async {
    _invoices.clear();
    _itemsByInvoice.clear();
    _paymentsByInvoice.clear();
    clearDraft();
    _error = null;
    notifyListeners();
  }

  /// Disposes the provider.
  @override
  void dispose() {
    super.dispose();
  }
}

/// Extension to find first element or null (Dart < 3.0 compatibility).
extension _FirstWhereOrNull<T> on Iterable<T> {
  T? firstWhereOrNull(bool Function(T) test) {
    for (final element in this) {
      if (test(element)) return element;
    }
    return null;
  }
}
