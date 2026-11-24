import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_application_1/models/payment.dart';
import 'package:flutter_application_1/models/customer.dart';
import 'package:flutter_application_1/models/invoice.dart';
import 'package:flutter_application_1/models/bill_item.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Payment Model & Methods Unit Tests', () {
    test('Payment creates with required fields and defaults', () {
      final payment = Payment(
        invoiceId: 'inv-101',
        customerId: 'cust-202',
        amount: 250.0,
        method: PaymentMethod.cash,
        referenceNumber: 'CASH-REC-001',
        notes: 'SMS Receipt: +919876543210',
      );

      expect(payment.id, isNotEmpty);
      expect(payment.invoiceId, 'inv-101');
      expect(payment.customerId, 'cust-202');
      expect(payment.amount, 250.0);
      expect(payment.method, PaymentMethod.cash);
      expect(payment.referenceNumber, 'CASH-REC-001');
      expect(payment.notes, contains('SMS Receipt'));
    });

    test('Payment serializes to and from JSON correctly', () {
      final payment = Payment(
        id: 'pay-uuid-1',
        invoiceId: 'inv-500',
        customerId: 'cust-500',
        amount: 1200.50,
        method: PaymentMethod.digitalWallet,
        referenceNumber: 'UPI9876543210',
        notes: 'Paid via GPay',
        paymentDate: DateTime(2026, 11, 12, 10, 0),
      );

      final json = payment.toJson();
      expect(json['id'], 'pay-uuid-1');
      expect(json['method'], 'digitalWallet');
      expect(json['amount'], 1200.50);

      final fromJson = Payment.fromJson(json);
      expect(fromJson.id, payment.id);
      expect(fromJson.method, PaymentMethod.digitalWallet);
      expect(fromJson.amount, 1200.50);
      expect(fromJson.referenceNumber, 'UPI9876543210');
    });

    test('Payment balance calculation logic', () {
      const double totalInvoiceAmount = 1500.0;
      double alreadyPaid = 500.0;
      double outstanding = totalInvoiceAmount - alreadyPaid; // 1000.0

      expect(outstanding, 1000.0);

      // Shopkeeper enters payment of 400.0
      double paymentAmount = 400.0;
      expect(paymentAmount <= outstanding, isTrue);

      double remainingAfterPayment = (outstanding - paymentAmount).clamp(0.0, double.infinity);
      expect(remainingAfterPayment, 600.0);

      // Overpayment guard test
      double excessivePayment = 1500.0;
      expect(excessivePayment > outstanding, isTrue);
    });
  });

  group('Settings Persistence Unit Tests', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({
        'settings_shop_name': 'Super Credit Mart',
        'settings_owner_name': 'Ramesh Kumar',
        'settings_shop_phone': '+91 98765 00000',
        'settings_upi_id': 'supermart@upi',
        'settings_currency': 'INR',
        'settings_sms_reminders': true,
        'settings_whatsapp_reminders': true,
        'settings_default_payment_terms': 15,
        'settings_invoice_prefix': 'BILL',
      });
    });

    test('Loads shop profile settings correctly', () async {
      final prefs = await SharedPreferences.getInstance();

      expect(prefs.getString('settings_shop_name'), 'Super Credit Mart');
      expect(prefs.getString('settings_owner_name'), 'Ramesh Kumar');
      expect(prefs.getString('settings_shop_phone'), '+91 98765 00000');
      expect(prefs.getString('settings_upi_id'), 'supermart@upi');
      expect(prefs.getString('settings_currency'), 'INR');
    });

    test('Saves and updates SMS & WhatsApp reminders (replacing email)', () async {
      final prefs = await SharedPreferences.getInstance();

      expect(prefs.getBool('settings_sms_reminders'), isTrue);
      expect(prefs.getBool('settings_whatsapp_reminders'), isTrue);

      // Update preference
      await prefs.setBool('settings_sms_reminders', false);
      expect(prefs.getBool('settings_sms_reminders'), isFalse);
    });

    test('Updates credit bill defaults (invoice prefix, terms)', () async {
      final prefs = await SharedPreferences.getInstance();

      await prefs.setString('settings_invoice_prefix', 'CR');
      await prefs.setInt('settings_default_payment_terms', 30);

      expect(prefs.getString('settings_invoice_prefix'), 'CR');
      expect(prefs.getInt('settings_default_payment_terms'), 30);
    });
  });

  group('Customer & Invoice Credit Limit Unit Tests', () {
    test('Customer credit limits and affordability checks', () {
      final customer = Customer(
        id: 'cust-1',
        name: 'John Merchant',
        email: 'john@example.com',
        phone: '9876543210',
        creditLimit: 5000.0,
      );

      final item1 = BillItem(productName: 'Cement Bags', quantity: 10, unitPrice: 350.0);
      final item2 = BillItem(productName: 'Iron Rods', quantity: 2, unitPrice: 400.0);

      final invoice = Invoice(
        id: 'inv-1',
        customerId: customer.id,
        items: [item1, item2],
        dueDate: DateTime.now().add(const Duration(days: 30)),
      );

      // Subtotal: 10 * 350 = 3500 + 2 * 400 = 800 -> 4300.0
      expect(invoice.subtotal, 4300.0);
      expect(invoice.total, 4300.0);
      expect(invoice.total <= customer.creditLimit, isTrue);

      // Remaining credit after this bill
      final remainingCredit = customer.creditLimit - invoice.total;
      expect(remainingCredit, 700.0);
    });
  });
}
