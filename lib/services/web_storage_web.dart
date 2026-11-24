// ignore: deprecated_member_use, avoid_web_libraries_in_flutter
// ignore: deprecated_member_use, avoid_web_libraries_in_flutter
import 'dart:html';

class WebStorage {
  static String? get(String key) => window.localStorage[key];
  static void set(String key, String value) {
    window.localStorage[key] = value;
    document.title = 'STORED $key (${value.length})';
  }
}