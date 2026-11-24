import 'package:local_auth/local_auth.dart';

/// Provides biometric authentication (fingerprint, face ID).
class BiometricAuthService {
  static final LocalAuthentication _auth = LocalAuthentication();

  /// Checks if biometric authentication is available on the device.
  static Future<bool> isAvailable() async {
    try {
      final canCheck = await _auth.canCheckBiometrics;
      final isDeviceSupported = await _auth.isDeviceSupported();
      return canCheck && isDeviceSupported;
    } catch (_) {
      return false;
    }
  }

  /// Returns the list of available biometric types.
  static Future<List<BiometricType>> getAvailableBiometrics() async {
    try {
      return await _auth.getAvailableBiometrics();
    } catch (_) {
      return [];
    }
  }

  /// Authenticates the user using biometrics.
  /// Returns true if authentication succeeded.
  static Future<bool> authenticate({String reason = 'Please authenticate to continue'}) async {
    try {
      return await _auth.authenticate(
        localizedReason: reason,
        options: const AuthenticationOptions(
          stickyAuth: true,
          biometricOnly: true,
        ),
      );
    } catch (_) {
      return false;
    }
  }
}