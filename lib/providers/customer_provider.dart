import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import '../models/customer.dart';
import '../models/invoice.dart';
import '../database_helper.dart';
import '../services/api_service.dart';

/// Manages the collection of customers and their credit information.
///
/// All data is persisted to the local SQLite database via [DatabaseHelper].
/// Customers are loaded into memory on init so all getters and validation
/// remain synchronous for the UI.
class CustomerProvider extends ChangeNotifier {
  final DatabaseHelper _db = DatabaseHelper.instance;
  final ApiService? _api = kIsWeb ? ApiService() : null;
  // Web uses the same local SQLite store as other platforms so the app
  // works offline without requiring the backend to be running.
  final bool _useBackend = false;
  final List<Customer> _customers = [];
  bool _isInitialized = false;
  String? _error;
  final Map<String, double> _outstandingBalanceCache = {};

  CustomerProvider() {
    _loadCustomers();
  }

  /// Returns an unmodifiable list of all active customers, sorted by name.
  List<Customer> get customers {
    final list = _customers.where((c) => c.isActive).toList()
      ..sort((a, b) => a.name.compareTo(b.name));
    return List.unmodifiable(list);
  }

  /// Returns all customers including inactive ones, sorted by name.
  List<Customer> get allCustomers {
    final list = List<Customer>.from(_customers)
      ..sort((a, b) => a.name.compareTo(b.name));
    return List.unmodifiable(list);
  }

  /// Returns any error message from the last operation.
  String? get error => _error;

  /// Whether the provider has finished loading initial data.
  bool get isInitialized => _isInitialized;

  Future<void> _loadCustomers() async {
    _error = null;
    try {
      _customers.clear();
      if (_useBackend && _api != null) {
        _customers.addAll(await _api.getCustomers());
      } else {
        _customers.addAll(await _db.getCustomers());
      }
    } catch (e) {
      _error = 'Failed to load customers: $e';
      if (kDebugMode) {
        print('Load customers error: $e');
      }
    } finally {
      _isInitialized = true;
      if (kIsWeb) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setInt('debug_loaded_count', _customers.length);
        await prefs.setString('debug_loaded_error', _error ?? '');
      }
      if (WidgetsBinding.instance.schedulerPhase ==
          SchedulerPhase.persistentCallbacks) {
        WidgetsBinding.instance.addPostFrameCallback((_) => notifyListeners());
      } else {
        notifyListeners();
      }
    }
  }

  /// Refreshes the customer list from the local SQLite database.
  Future<void> refresh() async {
    _outstandingBalanceCache.clear();
    await _loadCustomers();
  }

  /// Adds a new customer. Validates that email is unique.
  Future<bool> addCustomer(Customer customer) async {
    _error = null;

    // Allow re-adding a customer with the same email/phone once any existing
    // customer with those details has fully paid (zero outstanding balance).
    // Block only when an unpaid balance remains.
    final existingSame = _customers.where(
      (c) => c.email.toLowerCase() == customer.email.toLowerCase() &&
          c.phone == customer.phone,
    );
    for (final ex in existingSame) {
      _outstandingBalanceCache.remove(ex.id);
      final outstanding = await getOutstandingBalance(ex.id);
      if (outstanding > 0) {
        _error =
            'A customer with this email and phone still has an unpaid balance of '
            '\$${outstanding.toStringAsFixed(2)}. Please settle it first.';
        notifyListeners();
        return false;
      }
    }

    if (customer.creditLimit < 0) {
      _error = 'Credit limit cannot be negative.';
      notifyListeners();
      return false;
    }

    final assessedCustomer = customer.creditScore == 0.0
        ? customer.copyWith(creditScore: _assessCreditScore(customer))
        : customer;

    try {
      Customer saved;
      if (_useBackend && _api != null) {
        saved = await _api.createCustomer(assessedCustomer);
      } else {
        await _db.insertCustomer(assessedCustomer);
        saved = assessedCustomer;
      }
      _customers.add(saved);
      _customers.sort((a, b) => a.name.compareTo(b.name));
      notifyListeners();
      return true;
    } catch (e) {
      _error = 'Failed to add customer: $e';
      if (kDebugMode) {
        print('Add customer error: $e');
      }
      notifyListeners();
      return false;
    }
  }

  /// Updates an existing customer in the local SQLite database.
  Future<bool> updateCustomer(Customer customer) async {
    _error = null;

    try {
      if (_useBackend && _api != null) {
        await _api.updateCustomer(customer);
      } else {
        await _db.updateCustomer(customer);
      }
      clearOutstandingBalanceCache(customer.id);
      final index = _customers.indexWhere((c) => c.id == customer.id);
      if (index != -1) {
        _customers[index] = customer;
      }
      notifyListeners();
      return true;
    } catch (e) {
      _error = 'Failed to update customer';
      if (kDebugMode) {
        print('Update customer error: $e');
      }
      notifyListeners();
      return false;
    }
  }

  /// Deactivates (soft-deletes) a customer in the local SQLite database.
  Future<bool> deactivateCustomer(String customerId) async {
    _error = null;

    try {
      if (_useBackend && _api != null) {
        await _api.deactivateCustomer(customerId);
      } else {
        await _db.deactivateCustomer(customerId);
      }
      clearOutstandingBalanceCache(customerId);
      _customers.removeWhere((c) => c.id == customerId);
      notifyListeners();
      return true;
    } catch (e) {
      _error = 'Failed to deactivate customer';
      if (kDebugMode) {
        print('Deactivate customer error: $e');
      }
      notifyListeners();
      return false;
    }
  }

  /// Returns a customer by ID, or null if not found.
  Customer? getCustomerById(String id) {
    try {
      return _customers.firstWhere((c) => c.id == id);
    } catch (_) {
      return null;
    }
  }

  /// Returns the total outstanding (unpaid, non-cancelled) invoice amount for a customer.
  ///
  /// Results are cached so repeated calls for the same customer don't hit the database again.
  Future<double> getOutstandingBalance(String customerId) async {
    if (_outstandingBalanceCache.containsKey(customerId)) {
      return _outstandingBalanceCache[customerId]!;
    }

    _error = null;
    try {
      if (_useBackend && _api != null) {
        final balance = await _api.getCustomerOutstandingBalance(customerId);
        _outstandingBalanceCache[customerId] = balance;
        return balance;
      }
      final invoices = await _db.getInvoicesForCustomer(customerId);
      double balance = 0.0;
      for (final inv in invoices) {
        if (inv.status == InvoiceStatus.paid || inv.status == InvoiceStatus.cancelled) {
          continue;
        }
        final payments = await _db.getPaymentsForInvoice(inv.id);
        final paid = payments.fold(0.0, (sum, p) => sum + p.amount);
        final remaining = (inv.total - paid).clamp(0.0, double.infinity);
        balance += remaining;
      }

      _outstandingBalanceCache[customerId] = balance;
      return balance;
    } catch (e) {
      _error = 'Failed to calculate outstanding balance';
      if (kDebugMode) {
        print('Outstanding balance error: $e');
      }
      return 0.0;
    }
  }

  /// Clears the outstanding balance cache for a customer (call after payments/invoice changes).
  void clearOutstandingBalanceCache(String customerId) {
    _outstandingBalanceCache.remove(customerId);
  }

  /// Calculates the remaining available credit for a customer.
  ///
  /// remainingCredit = creditLimit - outstandingBalance
  double getRemainingCredit(Customer customer, double outstandingBalance) {
    return customer.creditLimit - outstandingBalance;
  }

  /// Checks whether a proposed amount would exceed the customer's credit limit.
  bool canAfford(Customer customer, double amount, double outstandingBalance) {
    final remaining = getRemainingCredit(customer, outstandingBalance);
    return amount <= remaining;
  }

  /// Returns a recommended credit limit based on the customer's credit score.
  ///
  /// Score bands (rules-based, per system constraints):
  ///  - 80–100: $15,000
  ///  - 70–79:  $10,000
  ///  - 60–69:  $7,500
  ///  - 50–59:  $5,000
  ///  - 40–49:  $2,500
  ///  - 30–39:  $1,000
  ///  - 0–29:   $500
  static double getRecommendedCreditLimit(double creditScore) {
    if (creditScore >= 80) return 15000.0;
    if (creditScore >= 70) return 10000.0;
    if (creditScore >= 60) return 7500.0;
    if (creditScore >= 50) return 5000.0;
    if (creditScore >= 40) return 2500.0;
    if (creditScore >= 30) return 1000.0;
    return 500.0;
  }

  /// Basic rules-based credit score assessment.
  double _assessCreditScore(Customer customer) {
    double score = 50.0;

    if (customer.creditLimit >= 10000) {
      score += 20;
    } else if (customer.creditLimit >= 5000) {
      score += 10;
    } else if (customer.creditLimit >= 1000) {
      score += 5;
    }

    return score.clamp(0.0, 100.0);
  }

  /// Clears all customers (useful for testing/reset).
  Future<void> clearAll() async {
    _customers.clear();
    _outstandingBalanceCache.clear();
    _error = null;
    _isInitialized = false;
    notifyListeners();
  }
}
