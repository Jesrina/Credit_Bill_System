import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import '../models/user.dart';
import '../models/role.dart';

/// Manages authentication state and the current user session.
class AuthProvider extends ChangeNotifier {
  static const String _userKey = 'auth_current_user';

  User? _currentUser;
  bool _isInitialized = false;
  String? _error;

  User? get currentUser => _currentUser;
  bool get isInitialized => _isInitialized;
  bool get isLoggedIn => _currentUser != null;
  String? get error => _error;

  UserRole get currentRole => _currentUser?.role ?? UserRole.merchant;

  /// Checks whether the current user has a specific permission.
  bool hasPermission(Permission permission) {
    return _currentUser?.hasPermission(permission) ?? false;
  }

  AuthProvider() {
    _loadSession();
  }

  Future<void> _loadSession() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_userKey);
      if (raw != null && raw.isNotEmpty) {
        final json = jsonDecode(raw) as Map<String, dynamic>;
        _currentUser = User.fromJson(json);
      }
    } catch (e) {
      if (kDebugMode) print('Failed to load session: $e');
    } finally {
      _isInitialized = true;
      if (WidgetsBinding.instance.schedulerPhase ==
          SchedulerPhase.persistentCallbacks) {
        WidgetsBinding.instance.addPostFrameCallback((_) => notifyListeners());
      } else {
        notifyListeners();
      }
    }
  }

  /// Authenticates a user with email, password, and role.
  /// For the offline MVP, this creates a session without server validation.
  Future<bool> login({
    required String email,
    required String password,
    required UserRole role,
    String? name,
  }) async {
    _error = null;
    if (email.trim().isEmpty || password.trim().isEmpty) {
      _error = 'Email and password are required.';
      notifyListeners();
      return false;
    }

    // For offline MVP, create a user session directly.
    // In production, this would validate against a backend.
    final user = User(
      name: name ?? email.split('@').first,
      email: email.trim(),
      role: role,
    );

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_userKey, jsonEncode(user.toJson()));
      _currentUser = user;
      notifyListeners();
      return true;
    } catch (e) {
      _error = 'Failed to save session.';
      if (kDebugMode) print('Login error: $e');
      notifyListeners();
      return false;
    }
  }

  /// Logs out the current user.
  Future<void> logout() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_userKey);
    } catch (e) {
      if (kDebugMode) print('Logout error: $e');
    }
    _currentUser = null;
    _error = null;
    notifyListeners();
  }

  /// Switches the current user's role (for demo/testing).
  Future<void> switchRole(UserRole newRole) async {
    if (_currentUser == null) return;
    final updated = _currentUser!.copyWith(role: newRole);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_userKey, jsonEncode(updated.toJson()));
      _currentUser = updated;
      notifyListeners();
    } catch (e) {
      if (kDebugMode) print('Switch role error: $e');
    }
  }
}