/// Security Log Sanitizer & Secret Redaction Engine (CT-019 / Architecture §8 / Security §6).
///
/// Invariants:
/// - Plaintext secrets (passwords, PINs, auth tokens, IBANs, bank account numbers)
///   must NEVER be written to application logs, crash reports, or database debug logs.
/// - Sanitizes structured JSON, URL query parameters, and freeform debug messages.
class SecurityLogSanitizer {
  const SecurityLogSanitizer._();

  static final RegExp _pinJsonRegex = RegExp(
    r'("pin"\s*:\s*)"([^"]+)"',
    caseSensitive: false,
  );
  static final RegExp _pinParamRegex = RegExp(
    r'(pin=)([0-9a-zA-Z]+)',
    caseSensitive: false,
  );
  static final RegExp _passwordJsonRegex = RegExp(
    r'("password"\s*:\s*)"([^"]+)"',
    caseSensitive: false,
  );
  static final RegExp _passwordParamRegex = RegExp(
    r'(password=)([^&\s]+)',
    caseSensitive: false,
  );
  static final RegExp _bearerTokenRegex = RegExp(
    r'Bearer\s+([A-Za-z0-9\-_\.]+)',
    caseSensitive: false,
  );
  static final RegExp _jwtRegex = RegExp(
    r'eyJ[A-Za-z0-9\-_]+\.[A-Za-z0-9\-_]+\.[A-Za-z0-9\-_]+',
  );
  static final RegExp _serviceRoleKeyRegex = RegExp(
    r'sb_secret_[A-Za-z0-9\-_]+|service_role',
    caseSensitive: false,
  );
  static final RegExp _pkIbanRegex = RegExp(
    r'\b(PK\d{2}[A-Z]{4})(\d{12})(\d{4})\b',
    caseSensitive: false,
  );
  static final RegExp _bankAccountRegex = RegExp(
    r'("?account_number"?\s*:\s*)"?([^",\s}]+)"?',
    caseSensitive: false,
  );

  /// Sanitizes [message] by redacting all sensitive secrets and identifiers.
  static String sanitize(String message) {
    var sanitized = message;

    // Redact PINs in JSON and query params
    sanitized = sanitized.replaceAllMapped(
      _pinJsonRegex,
      (m) => '${m[1]}"[REDACTED_PIN]"',
    );
    sanitized = sanitized.replaceAllMapped(
      _pinParamRegex,
      (m) => '${m[1]}[REDACTED_PIN]',
    );

    // Redact Passwords
    sanitized = sanitized.replaceAllMapped(
      _passwordJsonRegex,
      (m) => '${m[1]}"[REDACTED_PASSWORD]"',
    );
    sanitized = sanitized.replaceAllMapped(
      _passwordParamRegex,
      (m) => '${m[1]}[REDACTED_PASSWORD]',
    );

    // Redact Bearer Tokens & JWTs
    sanitized = sanitized.replaceAllMapped(
      _bearerTokenRegex,
      (m) => 'Bearer [REDACTED_TOKEN]',
    );
    sanitized = sanitized.replaceAllMapped(_jwtRegex, (m) => '[REDACTED_JWT]');

    // Redact Service Role references
    sanitized = sanitized.replaceAllMapped(
      _serviceRoleKeyRegex,
      (m) => '[BLOCKED_SERVICE_ROLE]',
    );

    // Mask IBANs: preserve bank prefix and last 4 digits
    sanitized = sanitized.replaceAllMapped(
      _pkIbanRegex,
      (m) => '${m[1]}************${m[3]}',
    );

    // Mask Bank Account Numbers
    sanitized = sanitized.replaceAllMapped(
      _bankAccountRegex,
      (m) => '${m[1]}"[REDACTED_ACCOUNT]"',
    );

    return sanitized;
  }

  /// Scans a text string or log output to detect if any unmasked secret exists.
  /// Returns `true` if any raw unmasked secret is detected.
  static bool containsRawSecret(String text) {
    if (_passwordJsonRegex.hasMatch(text) &&
        !text.contains('[REDACTED_PASSWORD]')) {
      return true;
    }
    if (_passwordParamRegex.hasMatch(text) &&
        !text.contains('[REDACTED_PASSWORD]')) {
      return true;
    }
    if (_bearerTokenRegex.hasMatch(text) &&
        !text.contains('[REDACTED_TOKEN]')) {
      return true;
    }
    if (_jwtRegex.hasMatch(text) && !text.contains('[REDACTED_JWT]')) {
      return true;
    }
    if (_serviceRoleKeyRegex.hasMatch(text) &&
        !text.contains('[BLOCKED_SERVICE_ROLE]')) {
      return true;
    }
    if (_pkIbanRegex.hasMatch(text) && !text.contains('************')) {
      return true;
    }
    if (_bankAccountRegex.hasMatch(text) &&
        !text.contains('[REDACTED_ACCOUNT]')) {
      return true;
    }
    return false;
  }
}
