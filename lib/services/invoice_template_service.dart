import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/bill_item.dart';

/// Manages reusable invoice templates stored in SharedPreferences.
class InvoiceTemplateService {
  static const String _key = 'invoice_templates';

  /// Returns all saved templates as a map of template name -> list of bill items.
  static Future<Map<String, List<BillItem>>> loadTemplates() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null || raw.isEmpty) return {};

    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return decoded.map((name, items) {
        final list = (items as List<dynamic>)
            .map((e) => BillItem.fromJson(e as Map<String, dynamic>))
            .toList();
        return MapEntry(name, list);
      });
    } catch (_) {
      return {};
    }
  }

  /// Saves a template with the given name and items.
  static Future<void> saveTemplate(String name, List<BillItem> items) async {
    final prefs = await SharedPreferences.getInstance();
    final templates = await loadTemplates();
    templates[name] = items;
    final encoded = jsonEncode(
      templates.map((name, items) => MapEntry(
            name,
            items.map((e) => e.toJson()).toList(),
          )),
    );
    await prefs.setString(_key, encoded);
  }

  /// Deletes a template by name.
  static Future<void> deleteTemplate(String name) async {
    final prefs = await SharedPreferences.getInstance();
    final templates = await loadTemplates();
    templates.remove(name);
    final encoded = jsonEncode(
      templates.map((name, items) => MapEntry(
            name,
            items.map((e) => e.toJson()).toList(),
          )),
    );
    await prefs.setString(_key, encoded);
  }
}