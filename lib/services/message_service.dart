import 'package:flutter/foundation.dart' show kIsWeb, debugPrint;
import 'package:url_launcher/url_launcher.dart';

/// Sends messages to customers through the device's messaging apps
/// (SMS app / WhatsApp) using [url_launcher].
///
/// - [sendSms] opens the default SMS composer with a pre-filled message.
/// - [sendWhatsApp] opens WhatsApp (app on mobile, WhatsApp Web on laptops)
///   with a pre-filled message via `wa.me`.
class MessageService {
  MessageService._();

  /// Strips everything except digits and a leading `+` so the number works
  /// in both `sms:` and `https://wa.me/` links.
  static String _normalizePhone(String phone) {
    var digits = phone.replaceAll(RegExp(r'[^\d+]'), '');
    if (digits.startsWith('+')) return digits;
    // wa.me requires the full number without '+'
    return digits;
  }

  /// Digits only, no `+` (required by wa.me links).
  static String _waPhone(String phone) =>
      _normalizePhone(phone).replaceAll('+', '');

  /// Builds the `sms:` URI for [phone] with [message] as the body.
  static Uri? buildSmsUri(String phone, String message) {
    final number = _normalizePhone(phone);
    if (number.isEmpty) return null;
    // Both `?body=` (Android) and `&body=` (iOS) are handled by url_launcher
    // when using queryParameters on the sms scheme.
    return Uri(
      scheme: 'sms',
      path: number,
      queryParameters: <String, String>{'body': message},
    );
  }

  /// Builds the `https://wa.me/<number>?text=<message>` URI.
  static Uri? buildWhatsAppUri(String phone, String message) {
    final number = _waPhone(phone);
    if (number.isEmpty) return null;
    return Uri.parse(
      'https://wa.me/$number?text=${Uri.encodeComponent(message)}',
    );
  }

  /// Opens the default SMS app with [message] pre-filled.
  /// Returns true if the app could be launched.
  static Future<bool> sendSms(String phone, String message) async {
    final uri = buildSmsUri(phone, message);
    if (uri == null) return false;
    return _launch(uri, fallbackSchemes: ['smsto', 'sms']);
  }

  /// Opens WhatsApp with [message] pre-filled for [phone].
  /// Returns true if WhatsApp (or WhatsApp Web) could be launched.
  static Future<bool> sendWhatsApp(String phone, String message) async {
    final uri = buildWhatsAppUri(phone, message);
    if (uri == null) return false;
    return _launch(uri, fallbackSchemes: const []);
  }

  /// Generic entry point so callers can pick a channel at runtime.
  static Future<bool> send({
    required MessageChannel channel,
    required String phone,
    required String message,
  }) {
    switch (channel) {
      case MessageChannel.sms:
        return sendSms(phone, message);
      case MessageChannel.whatsapp:
        return sendWhatsApp(phone, message);
    }
  }

  static Future<bool> _launch(
    Uri uri, {
    List<String> fallbackSchemes = const [],
  }) async {
    try {
      if (await launchUrl(uri, mode: LaunchMode.externalApplication)) {
        return true;
      }
      // Some devices report false even though the app opened; only try
      // fallbacks when we know the launch failed outright.
      for (final scheme in fallbackSchemes) {
        final fallback = uri.replace(scheme: scheme);
        if (await launchUrl(fallback, mode: LaunchMode.externalApplication)) {
          return true;
        }
      }
      return false;
    } catch (e) {
      debugPrint('MessageService: could not launch $uri -> $e');
      // On web, launching may be blocked by popup blockers even on success.
      if (kIsWeb) return false;
      return false;
    }
  }
}

/// Channels a message can be delivered through.
enum MessageChannel { sms, whatsapp }
