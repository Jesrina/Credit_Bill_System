import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'dart:convert';

/// Wraps flutter_secure_storage for secure key-value storage.
class SecureStorageService {
  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
    iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock),
  );

  /// Stores a value securely.
  static Future<void> write(String key, String value) async {
    await _storage.write(key: key, value: value);
  }

  /// Reads a value securely.
  static Future<String?> read(String key) async {
    return await _storage.read(key: key);
  }

  /// Deletes a value.
  static Future<void> delete(String key) async {
    await _storage.delete(key: key);
  }

  /// Deletes all stored values.
  static Future<void> deleteAll() async {
    await _storage.deleteAll();
  }

  /// Stores a JSON-serializable object.
  static Future<void> writeJson(String key, Map<String, dynamic> value) async {
    await _storage.write(key: key, value: jsonEncode(value));
  }

  /// Reads a JSON object.
  static Future<Map<String, dynamic>?> readJson(String key) async {
    final raw = await _storage.read(key: key);
    if (raw == null) return null;
    try {
      return jsonDecode(raw) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  /// Stores a sensitive credential (e.g., API key, token).
  static Future<void> storeCredential(String name, String value) async {
    await _storage.write(key: 'cred_$name', value: value);
  }

  /// Retrieves a sensitive credential.
  static Future<String?> getCredential(String name) async {
    return await _storage.read(key: 'cred_$name');
  }

  /// Deletes a sensitive credential.
  static Future<void> deleteCredential(String name) async {
    await _storage.delete(key: 'cred_$name');
  }
}