import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:path/path.dart';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';
import '../models/customer.dart';
import '../models/invoice.dart';
import '../models/bill_item.dart';
import '../models/payment.dart';
import '../models/inventory_item.dart';

/// Local storage for the Credit Bill System.
///
/// On native platforms this uses SQLite (sqflite).
/// On web it uses SharedPreferences (JSON) so the app works reliably in Chrome
/// without depending on the sqflite web plugin.
class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._internal();
  factory DatabaseHelper() => instance;

  DatabaseHelper._internal();

  static Database? _database;

  static const String _dbName = 'credit_bill.db';

  // ==================== Web (SharedPreferences) helpers ====================

  Future<List<Map<String, dynamic>>> _webLoad(String key) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(key);
    if (raw == null || raw.isEmpty) return <Map<String, dynamic>>[];
    final decoded = jsonDecode(raw);
    if (decoded is List) {
      return decoded
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    }
    return <Map<String, dynamic>>[];
  }

  Future<void> _webSave(String key, List<Map<String, dynamic>> list) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(key, jsonEncode(list));
  }

  // ==================== Database (native) ====================

  Future<Database> get database async {
    if (kIsWeb) {
      // Web path does not use SQLite.
      throw UnsupportedError('SQLite is not used on web.');
    }
    if (_database != null) return _database!;
    _database = await _initDB();
    return _database!;
  }

  Future<Database> _initDB() async {
    final dbDir = await getDatabasesPath();
    final dbPath = join(dbDir, _dbName);
    return await openDatabase(
      dbPath,
      version: 3,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS customers (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        email TEXT NOT NULL UNIQUE,
        phone TEXT NOT NULL,
        credit_limit REAL NOT NULL DEFAULT 0.0,
        credit_score REAL NOT NULL DEFAULT 50.0,
        created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
        is_active INTEGER NOT NULL DEFAULT 1
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS invoices (
        id TEXT PRIMARY KEY,
        customer_id TEXT NOT NULL,
        tax_rate REAL NOT NULL DEFAULT 0.0,
        due_date TEXT NOT NULL,
        payment_terms TEXT NOT NULL DEFAULT 'Net 30',
        status TEXT NOT NULL DEFAULT 'draft',
        created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
        paid_at TEXT NULL,
        notes TEXT NULL,
        late_fee REAL NOT NULL DEFAULT 0.0,
        FOREIGN KEY (customer_id) REFERENCES customers(id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS bill_items (
        id TEXT PRIMARY KEY,
        invoice_id TEXT NOT NULL,
        product_name TEXT NOT NULL,
        quantity INTEGER NOT NULL DEFAULT 1,
        unit_price REAL NOT NULL DEFAULT 0.0,
        line_total REAL NOT NULL DEFAULT 0.0,
        FOREIGN KEY (invoice_id) REFERENCES invoices(id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS payments (
        id TEXT PRIMARY KEY,
        invoice_id TEXT NOT NULL,
        customer_id TEXT NOT NULL,
        amount REAL NOT NULL DEFAULT 0.0,
        method TEXT NOT NULL DEFAULT 'cash',
        reference_number TEXT NULL,
        notes TEXT NULL,
        created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
        FOREIGN KEY (invoice_id) REFERENCES invoices(id) ON DELETE CASCADE,
        FOREIGN KEY (customer_id) REFERENCES customers(id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS inventory (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        description TEXT NULL,
        unit_price REAL NOT NULL DEFAULT 0.0,
        quantity_in_stock INTEGER NOT NULL DEFAULT 0,
        category TEXT NOT NULL DEFAULT 'General',
        created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
        is_active INTEGER NOT NULL DEFAULT 1
      )
    ''');

    await db.execute('CREATE INDEX IF NOT EXISTS idx_invoices_customer ON invoices(customer_id)');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_invoices_status ON invoices(status)');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_bill_items_invoice ON bill_items(invoice_id)');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_payments_invoice ON payments(invoice_id)');
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await db.execute('ALTER TABLE invoices ADD COLUMN late_fee REAL NOT NULL DEFAULT 0.0');
    }
    if (oldVersion < 3) {
      await db.execute('''
        CREATE TABLE IF NOT EXISTS inventory (
          id TEXT PRIMARY KEY,
          name TEXT NOT NULL,
          description TEXT NULL,
          unit_price REAL NOT NULL DEFAULT 0.0,
          quantity_in_stock INTEGER NOT NULL DEFAULT 0,
          category TEXT NOT NULL DEFAULT 'General',
          created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
          is_active INTEGER NOT NULL DEFAULT 1
        )
      ''');
    }
  }

  // ==================== Customers ====================

  Future<List<Customer>> getCustomers() async {
    if (kIsWeb) {
      final list = await _webLoad('customers');
      final customers = list.map(Customer.fromJson).toList()
        ..sort((a, b) => a.name.compareTo(b.name));
      return customers;
    }
    final db = await database;
    final maps = await db.query('customers', orderBy: 'name ASC');
    return List.generate(maps.length, (i) => Customer.fromJson(_rowToJson(maps[i])));
  }

  Future<Customer?> getCustomer(String id) async {
    if (kIsWeb) {
      final customers = await getCustomers();
      try {
        return customers.firstWhere((c) => c.id == id);
      } catch (_) {
        return null;
      }
    }
    final db = await database;
    final maps = await db.query('customers', where: 'id = ?', whereArgs: [id]);
    if (maps.isEmpty) return null;
    return Customer.fromJson(_rowToJson(maps.first));
  }

  Future<int> insertCustomer(Customer customer) async {
    if (kIsWeb) {
      final list = await _webLoad('customers');
      list.add(customer.toJson());
      await _webSave('customers', list);
      return 1;
    }
    final db = await database;
    return await db.insert('customers', _customerToDb(customer), conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<int> updateCustomer(Customer customer) async {
    if (kIsWeb) {
      final list = await _webLoad('customers');
      final idx = list.indexWhere((e) => e['id'] == customer.id);
      if (idx != -1) list[idx] = customer.toJson();
      await _webSave('customers', list);
      return 1;
    }
    final db = await database;
    return await db.update(
      'customers',
      _customerToDb(customer),
      where: 'id = ?',
      whereArgs: [customer.id],
    );
  }

  Future<int> deactivateCustomer(String id) async {
    if (kIsWeb) {
      final list = await _webLoad('customers');
      final idx = list.indexWhere((e) => e['id'] == id);
      if (idx != -1) list[idx]['isActive'] = false;
      await _webSave('customers', list);
      return 1;
    }
    final db = await database;
    return await db.update('customers', {'is_active': 0}, where: 'id = ?', whereArgs: [id]);
  }

  // ==================== Invoices ====================

  Future<List<Invoice>> getInvoices() async {
    if (kIsWeb) {
      final list = await _webLoad('invoices');
      final invoices = list.map(Invoice.fromJson).toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return invoices;
    }
    final db = await database;
    final maps = await db.query('invoices', orderBy: 'created_at DESC');
    final futures = maps.map((m) => _invoiceFromDbMap(_rowToJson(m), db));
    return Future.wait(futures);
  }

  Future<List<Invoice>> getInvoicesForCustomer(String customerId) async {
    if (kIsWeb) {
      final invoices = await getInvoices();
      return invoices.where((inv) => inv.customerId == customerId).toList();
    }
    final db = await database;
    final maps = await db.query(
      'invoices',
      where: 'customer_id = ?',
      whereArgs: [customerId],
      orderBy: 'created_at DESC',
    );
    final futures = maps.map((m) => _invoiceFromDbMap(_rowToJson(m), db));
    return Future.wait(futures);
  }

  Future<Invoice?> getInvoice(String id) async {
    if (kIsWeb) {
      final invoices = await getInvoices();
      try {
        return invoices.firstWhere((inv) => inv.id == id);
      } catch (_) {
        return null;
      }
    }
    final db = await database;
    final maps = await db.query('invoices', where: 'id = ?', whereArgs: [id]);
    if (maps.isEmpty) return null;
    return _invoiceFromDbMap(_rowToJson(maps.first), db);
  }

  Future<int> insertInvoice(Invoice invoice) async {
    if (kIsWeb) {
      final list = await _webLoad('invoices');
      list.add(invoice.toJson());
      await _webSave('invoices', list);
      return 1;
    }
    final db = await database;
    final batch = db.batch();

    batch.insert('invoices', _invoiceToDb(invoice), conflictAlgorithm: ConflictAlgorithm.replace);
    for (final item in invoice.items) {
      batch.insert('bill_items', _billItemToDb(item, invoice.id), conflictAlgorithm: ConflictAlgorithm.replace);
    }

    await batch.commit(noResult: true);
    return 1;
  }

  Future<int> updateInvoiceStatus(String id, String status, {String? paidAt}) async {
    if (kIsWeb) {
      final list = await _webLoad('invoices');
      final idx = list.indexWhere((e) => e['id'] == id);
      if (idx != -1) {
        list[idx]['status'] = status;
        list[idx]['paidAt'] = paidAt;
      }
      await _webSave('invoices', list);
      return 1;
    }
    final db = await database;
    return await db.update(
      'invoices',
      {'status': status, 'paid_at': paidAt},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<int> updateInvoiceLateFee(String id, double lateFee) async {
    if (kIsWeb) {
      final list = await _webLoad('invoices');
      final idx = list.indexWhere((e) => e['id'] == id);
      if (idx != -1) list[idx]['lateFee'] = lateFee;
      await _webSave('invoices', list);
      return 1;
    }
    final db = await database;
    return await db.update(
      'invoices',
      {'late_fee': lateFee},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<int> deleteInvoice(String id) async {
    if (kIsWeb) {
      final list = await _webLoad('invoices');
      list.removeWhere((e) => e['id'] == id);
      await _webSave('invoices', list);
      return 1;
    }
    final db = await database;
    return await db.delete('invoices', where: 'id = ?', whereArgs: [id]);
  }

  // ==================== Bill Items ====================

  Future<List<BillItem>> getBillItemsForInvoice(String invoiceId) async {
    if (kIsWeb) {
      final inv = await getInvoice(invoiceId);
      return inv?.items ?? <BillItem>[];
    }
    final db = await database;
    final maps = await db.query(
      'bill_items',
      where: 'invoice_id = ?',
      whereArgs: [invoiceId],
      orderBy: 'id',
    );
    return List.generate(maps.length, (i) => BillItem.fromJson(_rowToJson(maps[i])));
  }

  // ==================== Payments ====================

  Future<List<Payment>> getPaymentsForInvoice(String invoiceId) async {
    if (kIsWeb) {
      final list = await _webLoad('payments');
      return list
          .where((e) => e['invoiceId'] == invoiceId)
          .map(Payment.fromJson)
          .toList();
    }
    final db = await database;
    final maps = await db.query(
      'payments',
      where: 'invoice_id = ?',
      whereArgs: [invoiceId],
      orderBy: 'created_at DESC',
    );
    return List.generate(maps.length, (i) => Payment.fromJson(_rowToJson(maps[i])));
  }

  Future<int> insertPayment(Payment payment) async {
    if (kIsWeb) {
      final list = await _webLoad('payments');
      list.add(payment.toJson());
      await _webSave('payments', list);
      return 1;
    }
    final db = await database;
    return await db.insert('payments', _paymentToDb(payment), conflictAlgorithm: ConflictAlgorithm.replace);
  }

  // ==================== Dashboard ====================

  Future<Map<String, int>> getDashboardStats() async {
    if (kIsWeb) {
      final customers = await getCustomers();
      final invoices = await getInvoices();
      return {
        'totalCustomers': customers.length,
        'totalInvoices': invoices.length,
        'paidInvoices': invoices.where((i) => i.status == InvoiceStatus.paid).length,
        'overdueInvoices': invoices.where((i) => i.status == InvoiceStatus.overdue).length,
      };
    }
    final db = await database;
    final totalCustomers = Sqflite.firstIntValue(await db.rawQuery('SELECT COUNT(*) AS c FROM customers')) ?? 0;
    final totalInvoices = Sqflite.firstIntValue(await db.rawQuery('SELECT COUNT(*) AS c FROM invoices')) ?? 0;
    final paidInvoices = Sqflite.firstIntValue(
      await db.rawQuery("SELECT COUNT(*) AS c FROM invoices WHERE status = 'paid'"),
    ) ?? 0;
    final overdueInvoices = Sqflite.firstIntValue(
      await db.rawQuery("SELECT COUNT(*) AS c FROM invoices WHERE status = 'overdue'"),
    ) ?? 0;

    return {
      'totalCustomers': totalCustomers,
      'totalInvoices': totalInvoices,
      'paidInvoices': paidInvoices,
      'overdueInvoices': overdueInvoices,
    };
  }

  // ==================== Internal mapping helpers ====================

  Map<String, dynamic> _rowToJson(Map<String, dynamic> row) {
    final json = Map<String, dynamic>.from(row);
    if (json.containsKey('is_active')) {
      json['isActive'] = json['is_active'] == 1;
      json.remove('is_active');
    }
    if (json.containsKey('customer_id')) json['customerId'] = json['customer_id'];
    if (json.containsKey('credit_limit')) json['creditLimit'] = json['credit_limit'];
    if (json.containsKey('credit_score')) json['creditScore'] = json['credit_score'];
    if (json.containsKey('created_at')) json['createdAt'] = json['created_at'];
    if (json.containsKey('paid_at')) json['paidAt'] = json['paid_at'];
    if (json.containsKey('tax_rate')) json['taxRate'] = json['tax_rate'];
    if (json.containsKey('due_date')) json['dueDate'] = json['due_date'];
    if (json.containsKey('payment_terms')) json['paymentTerms'] = json['payment_terms'];
    if (json.containsKey('reference_number')) json['referenceNumber'] = json['reference_number'];
    if (json.containsKey('late_fee')) json['lateFee'] = json['late_fee'];
    if (json.containsKey('payment_date')) json['paymentDate'] = json['payment_date'];
    if (json.containsKey('amount') && !json.containsKey('payment_date')) {
      json['paymentDate'] = json['created_at'];
    }
    if (json.containsKey('product_name')) json['productName'] = json['product_name'];
    if (json.containsKey('unit_price')) json['unitPrice'] = json['unit_price'];
    if (json.containsKey('line_total')) json['lineTotal'] = json['line_total'];
    if (json.containsKey('invoice_id')) json['invoiceId'] = json['invoice_id'];
    if (json.containsKey('quantity_in_stock')) json['quantityInStock'] = json['quantity_in_stock'];
    return json;
  }

  Map<String, dynamic> _customerToDb(Customer c) => {
    'id': c.id,
    'name': c.name,
    'email': c.email,
    'phone': c.phone,
    'credit_limit': c.creditLimit,
    'credit_score': c.creditScore,
    'created_at': c.createdAt.toIso8601String(),
    'is_active': c.isActive ? 1 : 0,
  };

  Map<String, dynamic> _invoiceToDb(Invoice inv) => {
    'id': inv.id,
    'customer_id': inv.customerId,
    'tax_rate': inv.taxRate,
    'due_date': inv.dueDate.toIso8601String(),
    'payment_terms': inv.paymentTerms,
    'status': inv.status.name,
    'created_at': inv.createdAt.toIso8601String(),
    'paid_at': inv.paidAt?.toIso8601String(),
    'notes': inv.notes,
    'late_fee': inv.lateFee,
  };

  Map<String, dynamic> _billItemToDb(BillItem item, String invoiceId) => {
    'id': item.id,
    'invoice_id': invoiceId,
    'product_name': item.productName,
    'quantity': item.quantity,
    'unit_price': item.unitPrice,
    'line_total': item.lineTotal,
  };

  Map<String, dynamic> _paymentToDb(Payment p) => {
    'id': p.id,
    'invoice_id': p.invoiceId,
    'customer_id': p.customerId,
    'amount': p.amount,
    'method': p.method.name,
    'reference_number': p.referenceNumber,
    'notes': p.notes,
    'created_at': p.paymentDate.toIso8601String(),
  };

  Future<Invoice> _invoiceFromDbMap(Map<String, dynamic> json, Database db) async {
    final itemMaps = await db.query(
      'bill_items',
      where: 'invoice_id = ?',
      whereArgs: [json['id']],
    );
    final items = List.generate(itemMaps.length, (i) => BillItem.fromJson(_rowToJson(itemMaps[i])));

    return Invoice(
      id: json['id'],
      customerId: json['customerId'],
      items: items,
      taxRate: (json['taxRate'] as num).toDouble(),
      dueDate: DateTime.parse(json['dueDate']),
      paymentTerms: json['paymentTerms'] as String? ?? 'Net 30',
      status: InvoiceStatus.values.firstWhere(
        (e) => e.name == json['status'],
        orElse: () => InvoiceStatus.draft,
      ),
      createdAt: DateTime.parse(json['createdAt']),
      paidAt: json['paidAt'] != null ? DateTime.parse(json['paidAt']) : null,
      notes: json['notes'] as String?,
    );
  }

  // ==================== Inventory ====================

  Future<List<InventoryItem>> getInventory() async {
    if (kIsWeb) {
      final list = await _webLoad('inventory');
      final items = list.map(InventoryItem.fromJson).toList()
        ..sort((a, b) => a.name.compareTo(b.name));
      return items.where((i) => i.isActive).toList();
    }
    final db = await database;
    final maps = await db.query('inventory', where: 'is_active = 1', orderBy: 'name ASC');
    return List.generate(maps.length, (i) => InventoryItem.fromJson(_rowToJson(maps[i])));
  }

  Future<List<InventoryItem>> getAllInventory() async {
    if (kIsWeb) {
      final list = await _webLoad('inventory');
      final items = list.map(InventoryItem.fromJson).toList()
        ..sort((a, b) => a.name.compareTo(b.name));
      return items;
    }
    final db = await database;
    final maps = await db.query('inventory', orderBy: 'name ASC');
    return List.generate(maps.length, (i) => InventoryItem.fromJson(_rowToJson(maps[i])));
  }

  Future<int> insertInventoryItem(InventoryItem item) async {
    if (kIsWeb) {
      final list = await _webLoad('inventory');
      list.add(item.toJson());
      await _webSave('inventory', list);
      return 1;
    }
    final db = await database;
    return await db.insert('inventory', _inventoryToDb(item), conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<int> updateInventoryItem(InventoryItem item) async {
    if (kIsWeb) {
      final list = await _webLoad('inventory');
      final idx = list.indexWhere((e) => e['id'] == item.id);
      if (idx != -1) list[idx] = item.toJson();
      await _webSave('inventory', list);
      return 1;
    }
    final db = await database;
    return await db.update('inventory', _inventoryToDb(item), where: 'id = ?', whereArgs: [item.id]);
  }

  Future<int> deleteInventoryItem(String id) async {
    if (kIsWeb) {
      final list = await _webLoad('inventory');
      list.removeWhere((e) => e['id'] == id);
      await _webSave('inventory', list);
      return 1;
    }
    final db = await database;
    return await db.delete('inventory', where: 'id = ?', whereArgs: [id]);
  }

  Future<int> deactivateInventoryItem(String id) async {
    if (kIsWeb) {
      final list = await _webLoad('inventory');
      final idx = list.indexWhere((e) => e['id'] == id);
      if (idx != -1) list[idx]['isActive'] = false;
      await _webSave('inventory', list);
      return 1;
    }
    final db = await database;
    return await db.update('inventory', {'is_active': 0}, where: 'id = ?', whereArgs: [id]);
  }

  Map<String, dynamic> _inventoryToDb(InventoryItem i) => {
        'id': i.id,
        'name': i.name,
        'description': i.description,
        'unit_price': i.unitPrice,
        'quantity_in_stock': i.quantityInStock,
        'category': i.category,
        'created_at': i.createdAt.toIso8601String(),
        'is_active': i.isActive ? 1 : 0,
      };

  /// Closes the database connection. Call this when disposing the app.
  Future<void> close() async {
    if (kIsWeb) return;
    final db = await database;
    await db.close();
    _database = null;
  }
}