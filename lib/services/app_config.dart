import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show kIsWeb;

/// App configuration for the Credit Bill System.
///
/// Automatically uses http://10.0.2.2:5000 for Android emulator,
/// and http://localhost:5000 for Windows desktop, Chrome/Web, and iOS simulator.
class AppConfig {
  static String get apiBaseUrl {
    if (kIsWeb) return 'http://localhost:5000';
    if (Platform.isAndroid) return 'http://10.0.2.2:5000';
    return 'http://localhost:5000';
  }

  static const Duration requestTimeout = Duration(seconds: 30);
}
