import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// Simple connectivity service for offline mode detection.
///
/// In the offline-first MVP, the app works entirely from local SQLite.
/// This service provides a connectivity status that can be displayed in the UI.
class ConnectivityService extends ChangeNotifier {
  bool _isOnline = true;
  bool _isInitialized = false;

  bool get isOnline => _isOnline;
  bool get isOffline => !_isOnline;
  bool get isInitialized => _isInitialized;

  /// Initializes the connectivity service.
  /// For the offline MVP, we default to online and let the user toggle.
  Future<void> initialize() async {
    _isOnline = true;
    _isInitialized = true;
    // Avoid notifying listeners while the framework is building widgets.
    if (WidgetsBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      WidgetsBinding.instance.addPostFrameCallback((_) => notifyListeners());
    } else {
      notifyListeners();
    }
  }

  /// Toggles online/offline status (for demo/testing).
  void toggleConnectivity() {
    _isOnline = !_isOnline;
    notifyListeners();
  }

  /// Sets the connectivity status.
  void setOnline(bool online) {
    if (_isOnline != online) {
      _isOnline = online;
      notifyListeners();
    }
  }
}