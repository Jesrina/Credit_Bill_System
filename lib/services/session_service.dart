import 'package:flutter/foundation.dart';
import 'dart:async';

/// Manages user session timeout and auto-lock.
class SessionService extends ChangeNotifier {
  static const Duration defaultTimeout = Duration(minutes: 15);
  static const Duration warningBefore = Duration(minutes: 2);

  Duration _timeout = defaultTimeout;
  Timer? _timeoutTimer;
  Timer? _warningTimer;
  bool _isLocked = false;
  bool _showWarning = false;

  bool get isLocked => _isLocked;
  bool get showWarning => _showWarning;
  Duration get timeout => _timeout;

  /// Sets the session timeout duration.
  void setTimeout(Duration duration) {
    _timeout = duration;
    _resetTimer();
    notifyListeners();
  }

  /// Records user activity (resets the timeout timer).
  void recordActivity() {
    if (_isLocked) return;
    _resetTimer();
    if (_showWarning) {
      _showWarning = false;
      notifyListeners();
    }
  }

  /// Locks the session.
  void lock() {
    _isLocked = true;
    _showWarning = false;
    _cancelTimers();
    notifyListeners();
  }

  /// Unlocks the session (after re-authentication).
  void unlock() {
    _isLocked = false;
    _showWarning = false;
    _resetTimer();
    notifyListeners();
  }

  void _resetTimer() {
    _cancelTimers();
    _timeoutTimer = Timer(_timeout, () {
      lock();
    });
    _warningTimer = Timer(_timeout - warningBefore, () {
      _showWarning = true;
      notifyListeners();
    });
  }

  void _cancelTimers() {
    _timeoutTimer?.cancel();
    _warningTimer?.cancel();
    _timeoutTimer = null;
    _warningTimer = null;
  }

  /// Disposes the service.
  @override
  void dispose() {
    _cancelTimers();
    super.dispose();
  }
}