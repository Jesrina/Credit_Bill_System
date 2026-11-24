import '../models/payment.dart';

/// Abstract interface for payment gateway integrations.
///
/// Implementations can wrap Razorpay, Stripe, PayPal, etc.
/// For the offline MVP, payments are recorded manually; this interface
/// provides a hook for future online payment processing.
abstract class PaymentGatewayService {
  /// Initiates a payment for the given amount.
  ///
  /// Returns a transaction reference on success, or null on failure.
  Future<String?> processPayment({
    required double amount,
    required PaymentMethod method,
    required String invoiceId,
    required String customerId,
  });

  /// Verifies a payment by its transaction reference.
  Future<bool> verifyPayment(String transactionReference);

  /// Refunds a payment by its transaction reference.
  Future<bool> refundPayment(String transactionReference, {double? amount});
}

/// Default no-op implementation for offline/manual payments.
class ManualPaymentGateway implements PaymentGatewayService {
  @override
  Future<String?> processPayment({
    required double amount,
    required PaymentMethod method,
    required String invoiceId,
    required String customerId,
  }) async {
    // Manual payments are recorded directly; no gateway processing needed.
    return 'MANUAL-${DateTime.now().millisecondsSinceEpoch}';
  }

  @override
  Future<bool> verifyPayment(String transactionReference) async {
    return true;
  }

  @override
  Future<bool> refundPayment(String transactionReference, {double? amount}) async {
    return true;
  }
}