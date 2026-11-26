import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import '../models/inventory_item.dart';
import '../database_helper.dart';
import '../services/api_service.dart';

/// Manages the shop's inventory (products/items that can be added to invoices).
///
/// All data is persisted to the local SQLite database via [DatabaseHelper]
/// (or SharedPreferences on web), matching the pattern of other providers.
class InventoryProvider extends ChangeNotifier {
  final DatabaseHelper _db = DatabaseHelper.instance;
  final ApiService? _api = kIsWeb ? ApiService() : null;
  final bool _useBackend = false;

  final List<InventoryItem> _items = [];
  bool _isInitialized = false;
  String? _error;

  InventoryProvider() {
    _load();
  }

  List<InventoryItem> get items {
    final list = _items.where((i) => i.isActive).toList()
      ..sort((a, b) => a.name.compareTo(b.name));
    return List.unmodifiable(list);
  }

  List<InventoryItem> get allItems {
    final list = List<InventoryItem>.from(_items)
      ..sort((a, b) => a.name.compareTo(b.name));
    return List.unmodifiable(list);
  }

  bool get isInitialized => _isInitialized;
  String? get error => _error;

  Future<void> _load() async {
    _error = null;
    try {
      _items.clear();
      if (_useBackend && _api != null) {
        // Backend not implemented for inventory; fall through to local.
      }
      _items.addAll(await _db.getInventory());
    } catch (e) {
      _error = 'Failed to load inventory: $e';
      if (kDebugMode) print('Load inventory error: $e');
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

  Future<void> refresh() async {
    _items.clear();
    _items.addAll(await _db.getInventory());
    notifyListeners();
  }

  Future<bool> addItem(InventoryItem item) async {
    _error = null;
    try {
      await _db.insertInventoryItem(item);
      _items.add(item);
      notifyListeners();
      return true;
    } catch (e) {
      _error = 'Failed to add item: $e';
      notifyListeners();
      return false;
    }
  }

  Future<bool> updateItem(InventoryItem item) async {
    _error = null;
    try {
      await _db.updateInventoryItem(item);
      final idx = _items.indexWhere((i) => i.id == item.id);
      if (idx != -1) _items[idx] = item;
      notifyListeners();
      return true;
    } catch (e) {
      _error = 'Failed to update item: $e';
      notifyListeners();
      return false;
    }
  }

  Future<bool> deleteItem(String id) async {
    _error = null;
    try {
      await _db.deleteInventoryItem(id);
      _items.removeWhere((i) => i.id == id);
      notifyListeners();
      return true;
    } catch (e) {
      _error = 'Failed to delete item: $e';
      notifyListeners();
      return false;
    }
  }

  InventoryItem? getById(String id) {
    try {
      return _items.firstWhere((i) => i.id == id);
    } catch (_) {
      return null;
    }
  }
}
