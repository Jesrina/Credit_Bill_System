import 'package:uuid/uuid.dart';

/// Represents a customer in the Credit Bill System.
///
/// A customer can purchase goods on credit up to their assigned credit limit.
/// The system tracks their outstanding balance and remaining available credit.
class Customer {
  final String id;
  final String name;
  final String email;
  final String phone;
  final double creditLimit;
  final double creditScore; // 0-100, used for basic rules-based credit assessment
  final DateTime createdAt;
  bool isActive;

  Customer({
    String? id,
    required this.name,
    required this.email,
    required this.phone,
    required this.creditLimit,
    this.creditScore = 50.0,
    DateTime? createdAt,
    this.isActive = true,
  })  : id = id ?? const Uuid().v4(),
        createdAt = createdAt ?? DateTime.now();

  /// Creates a copy of this customer with the given fields replaced.
  Customer copyWith({
    String? id,
    String? name,
    String? email,
    String? phone,
    double? creditLimit,
    double? creditScore,
    DateTime? createdAt,
    bool? isActive,
  }) {
    return Customer(
      id: id ?? this.id,
      name: name ?? this.name,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      creditLimit: creditLimit ?? this.creditLimit,
      creditScore: creditScore ?? this.creditScore,
      createdAt: createdAt ?? this.createdAt,
      isActive: isActive ?? this.isActive,
    );
  }

  /// Creates a Customer from a JSON map (for API/local storage).
  factory Customer.fromJson(Map<String, dynamic> json) {
    return Customer(
      id: json['id'] as String,
      name: json['name'] as String,
      email: json['email'] as String,
      phone: json['phone'] as String,
      creditLimit: (json['creditLimit'] as num).toDouble(),
      creditScore: (json['creditScore'] as num).toDouble(),
      createdAt: DateTime.parse(json['createdAt'] as String),
      isActive: json['isActive'] as bool? ?? true,
    );
  }

  /// Converts this Customer to a JSON map.
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'email': email,
      'phone': phone,
      'creditLimit': creditLimit,
      'creditScore': creditScore,
      'createdAt': createdAt.toIso8601String(),
      'isActive': isActive,
    };
  }

  @override
  String toString() {
    return 'Customer(id: $id, name: $name, creditLimit: $creditLimit, creditScore: $creditScore)';
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
          other is Customer && runtimeType == other.runtimeType && id == other.id;

  @override
  int get hashCode => id.hashCode;
}
