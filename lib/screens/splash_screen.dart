import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../services/biometric_auth_service.dart';
import '../services/secure_storage_service.dart';

class SplashScreen extends StatefulWidget {
  /// When false (app resumed from background), the splash only shows the
  /// logo briefly and does not ask for biometrics again. Biometric unlock
  /// runs on cold starts ([showBiometric] = true, the default).
  final bool showBiometric;

  const SplashScreen({super.key, this.showBiometric = true});

  /// True while a splash screen instance is on screen. Used to avoid pushing
  /// a second splash when the app is resumed from the background.
  static bool visible = false;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  late Animation<double> _scaleAnimation;

  /// Whether the app must be unlocked with biometrics before continuing.
  bool _biometricRequired = false;
  bool _authFailed = false;
  bool _authInProgress = false;

  @override
  void initState() {
    super.initState();
    SplashScreen.visible = true;

    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );

    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeIn),
    );

    _scaleAnimation = Tween<double>(begin: 0.8, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeOutBack),
    );

    _animationController.forward();

    _startFlow();
  }

  /// Shows the logo for a moment, optionally asks for biometrics, then
  /// continues to the app. Runs on every cold start and on every resume
  /// from the background.
  Future<void> _startFlow() async {
    // Keep splash visible for at least 2 seconds for a polished feel
    await Future.delayed(const Duration(seconds: 2));
    if (!mounted) return;

    if (!kIsWeb && widget.showBiometric) {
      try {
        final enabled =
            await SecureStorageService.read('biometric_enabled') == 'true';
        if (enabled && await BiometricAuthService.isAvailable()) {
          setState(() => _biometricRequired = true);
          await _promptBiometric();
          return;
        }
      } catch (_) {
        // Secure storage unavailable (e.g. tests) - continue without lock.
      }
    }
    _finish();
  }

  Future<void> _promptBiometric() async {
    if (!mounted || _authInProgress) return;
    setState(() {
      _authInProgress = true;
      _authFailed = false;
    });
    final ok = await BiometricAuthService.authenticate(
      reason: 'Unlock Credit Bill System',
    );
    if (!mounted) return;
    if (ok) {
      _finish();
    } else {
      setState(() {
        _authInProgress = false;
        _authFailed = true;
      });
    }
  }

  /// Continues to the app: pops back when the splash was pushed over an
  /// existing screen (resume from background), otherwise navigates to the
  /// dashboard when a session exists or to the login screen.
  void _finish() {
    if (!mounted) return;
    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.pop();
      return;
    }
    final loggedIn = context.read<AuthProvider>().isLoggedIn;
    navigator.pushNamedAndRemoveUntil(
      loggedIn ? '/dashboard' : '/login',
      (route) => false,
    );
  }

  /// Fallback when biometrics fail or are cancelled: go to the login screen.
  void _usePasswordInstead() {
    if (!mounted) return;
    Navigator.of(context).pushNamedAndRemoveUntil('/login', (route) => false);
  }

  @override
  void dispose() {
    SplashScreen.visible = false;
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF5464D2), Color(0xFF2D3C96)],
          ),
        ),
        child: SafeArea(
          child: AnimatedBuilder(
            animation: _animationController,
            builder: (context, child) {
              return FadeTransition(
                opacity: _fadeAnimation,
                child: ScaleTransition(
                  scale: _scaleAnimation,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      // App logo (same artwork as the launcher icon)
                      Container(
                        width: 140,
                        height: 140,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(32),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.25),
                              blurRadius: 24,
                              offset: const Offset(0, 10),
                            ),
                          ],
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Image.asset(
                          'assets/images/logo.png',
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) =>
                              Container(
                            color: Colors.white,
                            child: const Icon(
                              Icons.receipt_long,
                              size: 70,
                              color: Colors.indigo,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 32),

                      // App name
                      const Text(
                        'Credit Bill System',
                        style: TextStyle(
                          fontSize: 32,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                          letterSpacing: 1.2,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 12),

                      // Tagline
                      Text(
                        'Multi-platform credit billing for shops and buyers',
                        style: TextStyle(
                          fontSize: 16,
                          color: Colors.white.withValues(alpha: 0.9),
                          fontWeight: FontWeight.w400,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 40),

                      if (_biometricRequired) ...[
                        Container(
                          width: 64,
                          height: 64,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.15),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            _authInProgress
                                ? Icons.fingerprint
                                : _authFailed
                                    ? Icons.lock
                                    : Icons.fingerprint,
                            size: 36,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          _authInProgress
                              ? 'Waiting for fingerprint…'
                              : _authFailed
                                  ? 'Authentication failed'
                                  : 'Unlock with fingerprint',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 15,
                          ),
                        ),
                        const SizedBox(height: 16),
                        if (!_authInProgress) ...[
                          OutlinedButton.icon(
                            onPressed: _promptBiometric,
                            icon: const Icon(Icons.fingerprint),
                            label: Text(_authFailed ? 'Try Again' : 'Unlock'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.white,
                              side: const BorderSide(color: Colors.white70),
                            ),
                          ),
                          const SizedBox(height: 8),
                          TextButton(
                            onPressed: _usePasswordInstead,
                            child: const Text(
                              'Use password instead',
                              style: TextStyle(color: Colors.white70),
                            ),
                          ),
                        ],
                      ] else ...[
                        // Loading indicator
                        const SizedBox(
                          width: 36,
                          height: 36,
                          child: CircularProgressIndicator(
                            valueColor: AlwaysStoppedAnimation<Color>(
                              Colors.white,
                            ),
                            strokeWidth: 3,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
