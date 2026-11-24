import 'package:uuid/uuid.dart';
import 'bill_item.dart';

/// Status of an invoice throughout its lifecycle.
enum InvoiceStatus {
  draft,
  sent,
  paid,
  overdue,
  cancelled,
}

/// Represents an invoice (bill) in the Credit Bill System.
///
/// An invoice belongs to a customer and contains multiple bill items.
/// It tracks the subtotal, tax, total amount, due date, and payment status.
class Invoice {
  final String id;
  final String customerId;
  final List<BillItem> items;
  final double taxRate; // as a decimal, e.g., 0.10 for 10%
  final DateTime dueDate;
  final String paymentTerms; // e.g., "Net 30"
  final InvoiceStatus status;
  final DateTime createdAt;
  final DateTime? paidAt;
  final String? notes;
  final double lateFee; // Late fee amount applied to overdue invoices
 
  Invoice({
    String? id,
    required this.customerId,
    required this.items,
    this.taxRate = 0.0,
    required this.dueDate,
    this.paymentTerms = 'Net 30',
    this.status = InvoiceStatus.draft,
    DateTime? createdAt,
    this.paidAt,
    this.notes,
    this.lateFee = 0.0,
  })  : id = id ?? const Uuid().v4(),
        createdAt = createdAt ?? DateTime.now();

  /// The subtotal of all items before tax.
  double get subtotal => items.fold(0.0, (sum, item) => sum + item.lineTotal);

  /// The calculated tax amount (subtotal × taxRate).
  double get taxAmount => subtotal * taxRate;

  /// The grand total including tax and late fees (subtotal + tax + lateFee).
  double get total => subtotal + taxAmount + lateFee;

  /// The number of items on this invoice.
  int get itemCount => items.length;

  /// Whether this invoice is overdue (past due date and not paid).
  bool get isOverdue =>
      status != InvoiceStatus.paid &&
      status != InvoiceStatus.cancelled &&
      DateTime.now().isAfter(dueDate);

  /// Creates a copy of this invoice with the given fields replaced.
  Invoice copyWith({
    String? id,
    String? customerId,
    List<BillItem>? items,
    double? taxRate,
    DateTime? dueDate,
    String? paymentTerms,
    InvoiceStatus? status,
    DateTime? createdAt,
    DateTime? paidAt,
    String? notes,
    double? lateFee,
  }) {
    return Invoice(
      id: id ?? this.id,
      customerId: customerId ?? this.customerId,
      items: items ?? this.items,
      taxRate: taxRate ?? this.taxRate,
      dueDate: dueDate ?? this.dueDate,
      paymentTerms: paymentTerms ?? this.paymentTerms,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
      paidAt: paidAt ?? this.paidAt,
      notes: notes ?? this.notes,
      lateFee: lateFee ?? this.lateFee,
    );
  }

  /// Creates an Invoice from a JSON map.
  factory Invoice.fromJson(Map<String, dynamic> json) {
    return Invoice(
      id: json['id'] as String,
      customerId: json['customerId'] as String,
      items: (json['items'] as List<dynamic>)
          .map((e) => BillItem.fromJson(e as Map<String, dynamic>))
          .toList(),
      taxRate: (json['taxRate'] as num).toDouble(),
      dueDate: DateTime.parse(json['dueDate'] as String),
      paymentTerms: json['paymentTerms'] as String? ?? 'Net 30',
      status: InvoiceStatus.values.firstWhere(
        (e) => e.name == json['status'],
        orElse: () => InvoiceStatus.draft,
      ),
      createdAt: DateTime.parse(json['createdAt'] as String),
      paidAt: json['paidAt'] != null ? DateTime.parse(json['paidAt']) : null,
      notes: json['notes'] as String?,
      lateFee: (json['lateFee'] as num?)?.toDouble() ?? 0.0,
    );
  }

  /// Converts this Invoice to a JSON map.
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'customerId': customerId,
      'items': items.map((e) => e.toJson()).toList(),
      'taxRate': taxRate,
      'dueDate': dueDate.toIso8601String(),
      'paymentTerms': paymentTerms,
      'status': status.name,
      'createdAt': createdAt.toIso8601String(),
      'paidAt': paidAt?.toIso8601String(),
      'notes': notes,
      'lateFee': lateFee,
    };
  }

  @override
  String toString() {
    return 'Invoice(id: $id, customerId: $customerId, total: $total, status: $status)';
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
          other is Invoice && runtimeType == other.runtimeType && id == other.id;

  @override
  int get hashCode => id.hashCode;
}
