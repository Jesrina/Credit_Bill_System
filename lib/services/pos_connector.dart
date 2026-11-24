import 'integration_service.dart';

/// POS system connector interface.
abstract class PosConnector implements ExternalConnector {
  @override
  IntegrationType get type => IntegrationType.pos;

  /// Pushes a sale/invoice to the POS system.
  Future<bool> pushSale(Map<String, dynamic> saleData);

  /// Pulls products from the POS system.
  Future<List<Map<String, dynamic>>> pullProducts();

  /// Pulls sales data from the POS system.
  Future<List<Map<String, dynamic>>> pullSales({DateTime? since});
}

/// Square POS connector implementation.
class SquarePosConnector extends PosConnector {
  String? _accessToken;
  String? _locationId;

  @override
  String get name => 'Square POS';

  @override
  Future<bool> connect(Map<String, dynamic> credentials) async {
    _accessToken = credentials['accessToken'] as String?;
    _locationId = credentials['locationId'] as String?;
    if (_accessToken == null || _locationId == null) return false;
    // In production: validate token with Square API
    await Future.delayed(const Duration(milliseconds: 500));
    return true;
  }

  @override
  Future<void> disconnect() async {
    _accessToken = null;
    _locationId = null;
  }

  @override
  Future<IntegrationStatus> checkStatus() async {
    if (_accessToken == null) return IntegrationStatus.disconnected;
    return IntegrationStatus.connected;
  }

  @override
  Future<SyncResult> sync(Map<String, dynamic> data) async {
    // Push invoices/sales to Square
    int pushed = 0;
    try {
      // In production: POST to Square Orders API
      await Future.delayed(const Duration(milliseconds: 200));
      pushed = (data['invoices'] as List?)?.length ?? 0;
      return SyncResult(success: true, recordsPushed: pushed);
    } catch (e) {
      return SyncResult(success: false, errorMessage: e.toString());
    }
  }

  @override
  Future<void> handleWebhook(Map<String, dynamic> payload) async {
    // Handle Square webhook (e.g., new order, payment update)
  }

  @override
  Future<bool> pushSale(Map<String, dynamic> saleData) async {
    // In production: POST to Square Orders API
    await Future.delayed(const Duration(milliseconds: 100));
    return true;
  }

  @override
  Future<List<Map<String, dynamic>>> pullProducts() async {
    // In production: GET from Square Catalog API
    await Future.delayed(const Duration(milliseconds: 200));
    return [];
  }

  @override
  Future<List<Map<String, dynamic>>> pullSales({DateTime? since}) async {
    // In production: GET from Square Orders API
    await Future.delayed(const Duration(milliseconds: 200));
    return [];
  }
}

/// Generic REST POS connector for custom POS systems.
class GenericPosConnector extends PosConnector {
  String? _baseUrl;
  String? _apiKey;

  @override
  String get name => 'Generic POS';

  @override
  Future<bool> connect(Map<String, dynamic> credentials) async {
    _baseUrl = credentials['baseUrl'] as String?;
    _apiKey = credentials['apiKey'] as String?;
    if (_baseUrl == null || _apiKey == null) return false;
    await Future.delayed(const Duration(milliseconds: 500));
    return true;
  }

  @override
  Future<void> disconnect() async {
    _baseUrl = null;
    _apiKey = null;
  }

  @override
  Future<IntegrationStatus> checkStatus() async {
    if (_baseUrl == null || _apiKey == null) return IntegrationStatus.disconnected;
    return IntegrationStatus.connected;
  }

  @override
  Future<SyncResult> sync(Map<String, dynamic> data) async {
    await Future.delayed(const Duration(milliseconds: 200));
    return SyncResult(success: true, recordsPushed: 0, recordsPulled: 0);
  }

  @override
  Future<void> handleWebhook(Map<String, dynamic> payload) async {}

  @override
  Future<bool> pushSale(Map<String, dynamic> saleData) async {
    await Future.delayed(const Duration(milliseconds: 100));
    return true;
  }

  @override
  Future<List<Map<String, dynamic>>> pullProducts() async => [];

  @override
  Future<List<Map<String, dynamic>>> pullSales({DateTime? since}) async => [];
}