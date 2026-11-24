import 'package:uuid/uuid.dart';

/// Method used to pay an invoice.
enum PaymentMethod {
  cash,
  creditCard,
  bankTransfer,
  digitalWallet,
}

/// Represents a payment made against an invoice.
class Payment {
  final String id;
  final String invoiceId;
  final String customerId;
  final double amount;
  final PaymentMethod method;
  final DateTime paymentDate;
  final String? referenceNumber;
  final String? notes;

  Payment({
    String? id,
    required this.invoiceId,
    required this.customerId,
    required this.amount,
    required this.method,
    DateTime? paymentDate,
    this.referenceNumber,
    this.notes,
  })  : id = id ?? const Uuid().v4(),
        paymentDate = paymentDate ?? DateTime.now();

  /// Creates a copy of this payment with the given fields replaced.
  Payment copyWith({
    String? id,
    String? invoiceId,
    String? customerId,
    double? amount,
    PaymentMethod? method,
    DateTime? paymentDate,
    String? referenceNumber,
    String? notes,
  }) {
    return Payment(
      id: id ?? this.id,
      invoiceId: invoiceId ?? this.invoiceId,
      customerId: customerId ?? this.customerId,
      amount: amount ?? this.amount,
      method: method ?? this.method,
      paymentDate: paymentDate ?? this.paymentDate,
      referenceNumber: referenceNumber ?? this.referenceNumber,
      notes: notes ?? this.notes,
    );
  }

  /// Creates a Payment from a JSON map.
  factory Payment.fromJson(Map<String, dynamic> json) {
    return Payment(
      id: json['id'] as String,
      invoiceId: json['invoiceId'] as String,
      customerId: json['customerId'] as String,
      amount: (json['amount'] as num).toDouble(),
      method: PaymentMethod.values.firstWhere(
        (e) => e.name == json['method'],
        orElse: () => PaymentMethod.cash,
      ),
      paymentDate: DateTime.parse(json['paymentDate'] as String),
      referenceNumber: json['referenceNumber'] as String?,
      notes: json['notes'] as String?,
    );
  }

  /// Converts this Payment to a JSON map.
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'invoiceId': invoiceId,
      'customerId': customerId,
      'amount': amount,
      'method': method.name,
      'paymentDate': paymentDate.toIso8601String(),
      'referenceNumber': referenceNumber,
      'notes': notes,
    };
  }

  @override
  String toString() {
    return 'Payment(id: $id, invoiceId: $invoiceId, amount: $amount, method: $method)';
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
          other is Payment && runtimeType == other.runtimeType && id == other.id;

  @override
  int get hashCode => id.hashCode;
}
