import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:provider/provider.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';
import 'package:sqflite/sqflite.dart' as sqflite;
import 'providers/customer_provider.dart';
import 'providers/invoice_provider.dart';
import 'providers/theme_provider.dart';
import 'providers/auth_provider.dart';
import 'providers/inventory_provider.dart';
import 'services/notification_service.dart';
import 'services/api_service.dart';
import 'services/connectivity_service.dart';
import 'services/sync_service.dart';
import 'services/integration_service.dart';
import 'services/audit_log_service.dart';
import 'services/security_monitoring_service.dart';
import 'services/session_service.dart';
import 'screens/security_screen.dart';
import 'screens/integration_management_screen.dart';
import 'screens/sync_status_screen.dart';
import 'screens/barcode_scanner_screen.dart';
import 'screens/splash_screen.dart';
import 'screens/login_screen.dart';
import 'screens/dashboard_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/customer_list_screen.dart';
import 'screens/customer_form_screen.dart';
import 'screens/create_invoice_screen.dart';
import 'screens/invoice_detail_screen.dart';
import 'screens/invoice_list_screen.dart';
import 'screens/reminders_screen.dart';
import 'screens/payment_history_screen.dart';
import 'screens/reports_screen.dart';
import 'screens/user_management_screen.dart';
import 'screens/payment_screen.dart';
import 'screens/inventory_screen.dart';
import 'screens/my_purchases_screen.dart';

final RouteObserver<ModalRoute<void>> routeObserver = RouteObserver<ModalRoute<void>>();

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (kIsWeb) {
    sqflite.databaseFactory = databaseFactoryFfiWeb;
  }
  await NotificationService.initialize();
  runApp(const CreditBillApp());
}

class CreditBillApp extends StatefulWidget {
  const CreditBillApp({super.key});

  @override
  State<CreditBillApp> createState() => _CreditBillAppState();
}

class _CreditBillAppState extends State<CreditBillApp>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Show the splash screen every time the app is reopened from the
  /// background (in addition to every cold start via `initialRoute`).
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !SplashScreen.visible) {
      final navigator = _navigatorKey.currentState;
      if (navigator != null) {
        navigator.push(MaterialPageRoute(
          builder: (_) => const SplashScreen(showBiometric: false),
        ));
      }
    }
  }

  static final GlobalKey<NavigatorState> _navigatorKey =
      GlobalKey<NavigatorState>();

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (_) => AuthProvider(),
        ),
        ChangeNotifierProvider(
          create: (_) => CustomerProvider(),
        ),
        ChangeNotifierProvider(
          create: (_) => InventoryProvider(),
        ),
        ChangeNotifierProvider(
          create: (_) => InvoiceProvider(),
        ),
        ChangeNotifierProvider(create: (_) => ThemeProvider()),
        ChangeNotifierProvider(create: (_) => ConnectivityService()..initialize()),
        Provider<ApiService>(create: (_) => ApiService()),
        ChangeNotifierProvider(create: (ctx) => SyncService(apiService: ctx.read<ApiService>())),
        ChangeNotifierProvider(create: (_) => IntegrationService()),
        ChangeNotifierProvider(create: (_) => AuditLogService()),
        ChangeNotifierProvider(
          create: (ctx) => SecurityMonitoringService(ctx.read<AuditLogService>()),
        ),
        ChangeNotifierProvider(create: (_) => SessionService()),
      ],
      child: Consumer<ThemeProvider>(
        builder: (context, themeProvider, child) {
          return MaterialApp(
            title: 'CreditBillSystem',
            debugShowCheckedModeBanner: false,
            navigatorKey: _navigatorKey,
            themeMode: themeProvider.themeMode,
            theme: _lightTheme(),
            darkTheme: _darkTheme(),
            navigatorObservers: [routeObserver],
            initialRoute: '/splash',
            routes: {
              '/splash': (context) => const SplashScreen(),
              '/login': (context) => const LoginScreen(),
              '/settings': (context) => const SettingsScreen(),
              '/dashboard': (context) => const DashboardScreen(),
              '/customers': (context) => const CustomerListScreen(),
              '/customer-form': (context) => const CustomerFormScreen(),
              '/customer-form/:id': (context) => const CustomerFormScreen(),
              '/create-invoice': (context) => const CreateInvoiceScreen(),
              '/invoices': (context) => const InvoiceListScreen(),
              '/reminders': (context) => const RemindersScreen(),
              '/payment-history': (context) => const PaymentHistoryScreen(),
              '/reports': (context) => const ReportsScreen(),
              '/users': (context) => const UserManagementScreen(),
              '/sync': (context) => const SyncStatusScreen(),
              '/integrations': (context) => const IntegrationManagementScreen(),
              '/security': (context) => const SecurityScreen(),
              '/barcode-scanner': (context) => const BarcodeScannerScreen(),
              '/payment': (context) => const PaymentScreen(),
              '/inventory': (context) => const InventoryScreen(),
              '/my-purchases': (context) => const MyPurchasesScreen(),
            },
            onGenerateRoute: (settings) {
              // Handle dynamic routes like /customer-form/:id
              if (settings.name == '/customer-form/new') {
                return MaterialPageRoute(
                  builder: (_) => const CustomerFormScreen(),
                );
              }
              if (settings.name == '/invoice-detail') {
                final invoiceId = settings.arguments as String?;
                return MaterialPageRoute(
                  builder: (_) => InvoiceDetailScreen(invoiceId: invoiceId),
                );
              }
              return null;
            },
          );
        },
      ),
    );
  }

  static ThemeData _lightTheme() {
    return ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: Colors.indigo,
        brightness: Brightness.light,
      ),
      appBarTheme: const AppBarTheme(
        centerTitle: true,
        elevation: 0,
      ),
      cardTheme: CardThemeData(
        elevation: 2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.grey.shade50,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          padding: const EdgeInsets.symmetric(vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
    );
  }

  static ThemeData _darkTheme() {
    return ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: Colors.indigo,
        brightness: Brightness.dark,
      ),
      appBarTheme: const AppBarTheme(
        centerTitle: true,
        elevation: 0,
      ),
      cardTheme: CardThemeData(
        elevation: 2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.grey.shade900,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          padding: const EdgeInsets.symmetric(vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
    );
  }
}

/// Convenience extension to read providers with shorter syntax.
extension ProviderExtensions on BuildContext {
  CustomerProvider get customerProvider =>
      Provider.of<CustomerProvider>(this, listen: false);
  InvoiceProvider get invoiceProvider =>
      Provider.of<InvoiceProvider>(this, listen: false);
}
