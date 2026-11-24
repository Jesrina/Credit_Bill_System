import 'integration_service.dart';

/// Payment gateway connector interface extending ExternalConnector.
abstract class PaymentGatewayConnector implements ExternalConnector {
  @override
  IntegrationType get type => IntegrationType.paymentGateway;

  /// Processes a payment through the gateway.
  Future<GatewayPaymentResult> processPayment({
    required double amount,
    required String currency,
    required String customerId,
    required String invoiceId,
    Map<String, dynamic>? metadata,
  });

  /// Refunds a payment.
  Future<bool> refund(String transactionId, {double? amount});

  /// Gets the status of a transaction.
  Future<String> getTransactionStatus(String transactionId);
}

/// Result of a gateway payment.
class GatewayPaymentResult {
  final bool success;
  final String? transactionId;
  final String? errorMessage;
  final Map<String, dynamic>? gatewayResponse;

  GatewayPaymentResult({
    required this.success,
    this.transactionId,
    this.errorMessage,
    this.gatewayResponse,
  });
}

/// Razorpay connector implementation.
class RazorpayConnector extends PaymentGatewayConnector {
  String? _keyId;
  String? _keySecret;

  @override
  String get name => 'Razorpay';

  @override
  Future<bool> connect(Map<String, dynamic> credentials) async {
    _keyId = credentials['keyId'] as String?;
    _keySecret = credentials['keySecret'] as String?;
    if (_keyId == null || _keySecret == null) return false;
    await Future.delayed(const Duration(milliseconds: 500));
    return true;
  }

  @override
  Future<void> disconnect() async {
    _keyId = null;
    _keySecret = null;
  }

  @override
  Future<IntegrationStatus> checkStatus() async {
    if (_keyId == null) return IntegrationStatus.disconnected;
    return IntegrationStatus.connected;
  }

  @override
  Future<SyncResult> sync(Map<String, dynamic> data) async {
    await Future.delayed(const Duration(milliseconds: 200));
    return SyncResult(success: true);
  }

  @override
  Future<void> handleWebhook(Map<String, dynamic> payload) async {
    // Handle Razorpay webhook (payment.captured, payment.failed, etc.)
  }

  @override
  Future<GatewayPaymentResult> processPayment({
    required double amount,
    required String currency,
    required String customerId,
    required String invoiceId,
    Map<String, dynamic>? metadata,
  }) async {
    // In production: create Razorpay order and process payment
    await Future.delayed(const Duration(milliseconds: 300));
    return GatewayPaymentResult(
      success: true,
      transactionId: 'rzp_${DateTime.now().millisecondsSinceEpoch}',
      gatewayResponse: {'status': 'captured'},
    );
  }

  @override
  Future<bool> refund(String transactionId, {double? amount}) async {
    await Future.delayed(const Duration(milliseconds: 200));
    return true;
  }

  @override
  Future<String> getTransactionStatus(String transactionId) async {
    await Future.delayed(const Duration(milliseconds: 100));
    return 'captured';
  }
}

/// Stripe connector implementation.
class StripeConnector extends PaymentGatewayConnector {
  String? _secretKey;

  @override
  String get name => 'Stripe';

  @override
  Future<bool> connect(Map<String, dynamic> credentials) async {
    _secretKey = credentials['secretKey'] as String?;
    if (_secretKey == null) return false;
    await Future.delayed(const Duration(milliseconds: 500));
    return true;
  }

  @override
  Future<void> disconnect() async {
    _secretKey = null;
  }

  @override
  Future<IntegrationStatus> checkStatus() async {
    if (_secretKey == null) return IntegrationStatus.disconnected;
    return IntegrationStatus.connected;
  }

  @override
  Future<SyncResult> sync(Map<String, dynamic> data) async {
    await Future.delayed(const Duration(milliseconds: 200));
    return SyncResult(success: true);
  }

  @override
  Future<void> handleWebhook(Map<String, dynamic> payload) async {
    // Handle Stripe webhook (payment_intent.succeeded, etc.)
  }

  @override
  Future<GatewayPaymentResult> processPayment({
    required double amount,
    required String currency,
    required String customerId,
    required String invoiceId,
    Map<String, dynamic>? metadata,
  }) async {
    await Future.delayed(const Duration(milliseconds: 300));
    return GatewayPaymentResult(
      success: true,
      transactionId: 'pi_${DateTime.now().millisecondsSinceEpoch}',
      gatewayResponse: {'status': 'succeeded'},
    );
  }

  @override
  Future<bool> refund(String transactionId, {double? amount}) async {
    await Future.delayed(const Duration(milliseconds: 200));
    return true;
  }

  @override
  Future<String> getTransactionStatus(String transactionId) async {
    await Future.delayed(const Duration(milliseconds: 100));
    return 'succeeded';
  }
}