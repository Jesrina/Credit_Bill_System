import 'package:uuid/uuid.dart';

/// Represents a single line item on a bill/invoice.
///
/// Each item has a product name, quantity, and unit price.
/// The line total is calculated as quantity * unitPrice.
class BillItem {
  final String id;
  final String productName;
  final int quantity;
  final double unitPrice;

  BillItem({
    String? id,
    required this.productName,
    required this.quantity,
    required this.unitPrice,
  }) : id = id ?? const Uuid().v4();

  /// The calculated line total for this item (quantity × unitPrice).
  double get lineTotal => quantity * unitPrice;

  /// Creates a copy of this bill item with the given fields replaced.
  BillItem copyWith({
    String? id,
    String? productName,
    int? quantity,
    double? unitPrice,
  }) {
    return BillItem(
      id: id ?? this.id,
      productName: productName ?? this.productName,
      quantity: quantity ?? this.quantity,
      unitPrice: unitPrice ?? this.unitPrice,
    );
  }

  /// Creates a BillItem from a JSON map.
  factory BillItem.fromJson(Map<String, dynamic> json) {
    return BillItem(
      id: json['id'] as String,
      productName: json['productName'] as String,
      quantity: json['quantity'] as int,
      unitPrice: (json['unitPrice'] as num).toDouble(),
    );
  }

  /// Converts this BillItem to a JSON map.
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'productName': productName,
      'quantity': quantity,
      'unitPrice': unitPrice,
    };
  }

  @override
  String toString() {
    return 'BillItem(id: $id, product: $productName, qty: $quantity, unitPrice: $unitPrice)';
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
          other is BillItem && runtimeType == other.runtimeType && id == other.id;

  @override
  int get hashCode => id.hashCode;
}
