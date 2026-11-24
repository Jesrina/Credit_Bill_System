// No platform-specific imports needed

/// Provides input validation and sanitization utilities.
class InputValidationService {
  /// Sanitizes a string by removing potentially dangerous characters.
  static String sanitize(String input) {
    // Remove HTML tags
    String result = input.replaceAll(RegExp(r'<[^>]*>'), '');
    // Remove script tags and their content
    result = result.replaceAll(RegExp(r'<script[^>]*>.*?</script>', caseSensitive: false, dotAll: true), '');
    // Trim whitespace
    result = result.trim();
    return result;
  }

  /// Validates an email address.
  static bool isValidEmail(String email) {
    return RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$').hasMatch(email.trim());
  }

  /// Validates a phone number (basic).
  static bool isValidPhone(String phone) {
    final cleaned = phone.replaceAll(RegExp(r'[\s\-\(\)]'), '');
    return RegExp(r'^\+?[0-9]{7,15}$').hasMatch(cleaned);
  }

  /// Validates a positive number.
  static bool isValidPositiveNumber(String value) {
    final parsed = double.tryParse(value);
    return parsed != null && parsed >= 0;
  }

  /// Validates a credit score (0-100).
  static bool isValidCreditScore(String value) {
    final parsed = double.tryParse(value);
    return parsed != null && parsed >= 0 && parsed <= 100;
  }

  /// Validates a non-empty string with max length.
  static bool isValidText(String value, {int maxLength = 255}) {
    final trimmed = value.trim();
    return trimmed.isNotEmpty && trimmed.length <= maxLength;
  }

  /// Sanitizes a filename to prevent path traversal.
  static String sanitizeFilename(String filename) {
    return filename.replaceAll(RegExp(r'[\/\\:*?"<>|]'), '_');
  }

  /// Checks if a string contains SQL injection patterns.
  static bool containsSqlInjection(String input) {
    final patterns = [
      RegExp(r"'\s*(OR|AND)\s*", caseSensitive: false),
      RegExp(r"--", caseSensitive: false),
      RegExp(r";\s*(DROP|DELETE|UPDATE|INSERT)", caseSensitive: false),
      RegExp(r"UNION\s+SELECT", caseSensitive: false),
    ];
    return patterns.any((p) => p.hasMatch(input));
  }

  /// Checks if a string contains XSS patterns.
  static bool containsXss(String input) {
    final patterns = [
      RegExp(r'<script', caseSensitive: false),
      RegExp(r'javascript:', caseSensitive: false),
      RegExp(r'on\w+\s*=', caseSensitive: false),
      RegExp(r'<iframe', caseSensitive: false),
    ];
    return patterns.any((p) => p.hasMatch(input));
  }

  /// Full validation: checks for empty, SQL injection, and XSS.
  static String? validateInput(String input, {String fieldName = 'Field', int maxLength = 255}) {
    if (input.trim().isEmpty) {
      return '$fieldName is required.';
    }
    if (input.trim().length > maxLength) {
      return '$fieldName must be at most $maxLength characters.';
    }
    if (containsSqlInjection(input)) {
      return '$fieldName contains invalid characters.';
    }
    if (containsXss(input)) {
      return '$fieldName contains invalid characters.';
    }
    return null;
  }
}