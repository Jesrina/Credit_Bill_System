import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_application_1/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('CreditBillApp initializes and renders', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const CreditBillApp());
    expect(find.byType(CreditBillApp), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
  });
}
