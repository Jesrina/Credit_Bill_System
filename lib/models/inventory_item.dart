import 'package:uuid/uuid.dart';

/// Represents a product/item in the shop's inventory.
///
/// Inventory items can be selected when creating credit invoices, so the
/// customer's bill reflects exactly which items were purchased and the
/// balance can be traced back to those items.
class InventoryItem {
  final String id;
  final String name;
  final String? description;
  final double unitPrice;
  final int quantityInStock;
  final String category;
  final DateTime createdAt;
  final bool isActive;

  InventoryItem({
    String? id,
    required this.name,
    this.description,
    required this.unitPrice,
    this.quantityInStock = 0,
    this.category = 'General',
    DateTime? createdAt,
    this.isActive = true,
  })  : id = id ?? const Uuid().v4(),
        createdAt = createdAt ?? DateTime.now();

  InventoryItem copyWith({
    String? id,
    String? name,
    String? description,
    double? unitPrice,
    int? quantityInStock,
    String? category,
    DateTime? createdAt,
    bool? isActive,
  }) {
    return InventoryItem(
      id: id ?? this.id,
      name: name ?? this.name,
      description: description ?? this.description,
      unitPrice: unitPrice ?? this.unitPrice,
      quantityInStock: quantityInStock ?? this.quantityInStock,
      category: category ?? this.category,
      createdAt: createdAt ?? this.createdAt,
      isActive: isActive ?? this.isActive,
    );
  }

  factory InventoryItem.fromJson(Map<String, dynamic> json) {
    return InventoryItem(
      id: json['id'] as String,
      name: json['name'] as String,
      description: json['description'] as String?,
      unitPrice: (json['unitPrice'] as num).toDouble(),
      quantityInStock: (json['quantityInStock'] as num?)?.toInt() ?? 0,
      category: json['category'] as String? ?? 'General',
      createdAt: DateTime.parse(json['createdAt'] as String),
      isActive: json['isActive'] as bool? ?? true,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'description': description,
      'unitPrice': unitPrice,
      'quantityInStock': quantityInStock,
      'category': category,
      'createdAt': createdAt.toIso8601String(),
      'isActive': isActive,
    };
  }

  @override
  String toString() => 'InventoryItem($name, \$${unitPrice.toStringAsFixed(2)})';

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is InventoryItem && runtimeType == other.runtimeType && id == other.id;

  @override
  int get hashCode => id.hashCode;
}
