import 'dart:async';
import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:isolate';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'security_log_sanitizer.dart';

/// Manages local device PIN storage with cryptographic salting and PBKDF2 hashing.
///
/// How the salt and key derivation work:
/// - During PIN setup/enrollment, a cryptographically secure random 16-byte salt
///   is generated once.
/// - The verifier is derived using PBKDF2-HMAC-SHA256 in a background isolate
///   with [pbkdf2Iterations] iterations and stored with its salt in a single
///   versioned record (`v2:pbkdf2_sha256:<iter>:<saltHex>:<hashHex>`).
/// - Storing the salt and hash in one `local_pin_hash` write ensures a crash
///   between writes can never leave a mismatched salt/hash pair.
/// - Legacy bare SHA-256 hashes (and legacy 4-part v2 hashes) read `local_pin_salt`
///   and, on successful unlock, transparently upgrade in-place to the 5-part v2
///   format in a single write before removing `local_pin_salt`.
class PinStorageService {
  PinStorageService({FlutterSecureStorage? storage})
    : _storage =
          storage ??
          const FlutterSecureStorage(
            aOptions: AndroidOptions(resetOnError: true),
            mOptions: MacOsOptions(usesDataProtectionKeychain: false),
          );

  final FlutterSecureStorage _storage;

  /// Serializes concurrent [verifyPin] calls so attempt counting and lockout checks are atomic.
  Future<void> _verifyLock = Future<void>.value();

  Future<T> _withVerifyLock<T>(Future<T> Function() action) async {
    final previous = _verifyLock;
    final current = Completer<void>();
    _verifyLock = current.future;
    try {
      await previous;
      return await action();
    } finally {
      current.complete();
    }
  }

  /// In-memory fallback in case the host environment restricts native keychain operations.
  static final Map<String, String> _memoryFallback = {};

  static const String _keyPinSalt = 'local_pin_salt';
  static const String _keyPinHash = 'local_pin_hash';
  static const String _keyFailedAttempts = 'local_pin_failed_attempts';
  static const String _keyLockoutUntil = 'local_pin_lockout_until';
  static const String _hashVersionPrefix = 'v2:pbkdf2_sha256';
  static const int minPbkdf2Iterations = 100000;
  static const int maxPbkdf2Iterations = 1000000;
  static const int pbkdf2Iterations = 210000;
  static const int _pbkdf2KeyLengthBytes = 32;
  static const int _saltLengthBytes = 16;
  static const int maxFailedAttempts = 5;
  static const Duration lockoutDuration = Duration(minutes: 10);

  Future<void> _write(String key, String value) async {
    try {
      await _storage.write(key: key, value: value);
    } on PlatformException catch (e) {
      developer.log(
        SecurityLogSanitizer.sanitize(
          'FlutterSecureStorage write failed ($e). Using in-memory fallback.',
        ),
        name: 'PinStorageService',
      );
      _memoryFallback[key] = value;
    } catch (e) {
      developer.log(
        SecurityLogSanitizer.sanitize(
          'Unexpected storage write failure ($e). Using in-memory fallback.',
        ),
        name: 'PinStorageService',
      );
      _memoryFallback[key] = value;
    }
  }

  Future<String?> _read(String key) async {
    try {
      final val = await _storage.read(key: key);
      if (val != null) return val;
    } on PlatformException catch (e) {
      developer.log(
        SecurityLogSanitizer.sanitize(
          'FlutterSecureStorage read failed ($e). Reading from in-memory fallback.',
        ),
        name: 'PinStorageService',
      );
    } catch (e) {
      developer.log(
        SecurityLogSanitizer.sanitize(
          'Unexpected storage read failure ($e). Reading from in-memory fallback.',
        ),
        name: 'PinStorageService',
      );
    }
    return _memoryFallback[key];
  }

  Future<void> _delete(String key) async {
    try {
      await _storage.delete(key: key);
    } on PlatformException catch (e) {
      developer.log(
        SecurityLogSanitizer.sanitize(
          'FlutterSecureStorage delete failed ($e). Clearing in-memory fallback.',
        ),
        name: 'PinStorageService',
      );
    } catch (e) {
      developer.log(
        SecurityLogSanitizer.sanitize(
          'Unexpected storage delete failure ($e). Clearing in-memory fallback.',
        ),
        name: 'PinStorageService',
      );
    }
    _memoryFallback.remove(key);
  }

  /// Checks if a PIN has been enrolled on this device.
  Future<bool> hasEnrolledPin() async {
    final hash = await _read(_keyPinHash);
    return hash != null && hash.isNotEmpty;
  }

  /// Sets up a new 6-digit PIN.
  /// Generates a random 16-byte salt and stores a single-record versioned
  /// PBKDF2-HMAC-SHA256 verifier (`v2:pbkdf2_sha256:<iter>:<saltHex>:<hashHex>`)
  /// into secure storage.
  ///
  /// Invariants (CT-014 / SEC-AUTH-02):
  /// - PIN must be exactly 6 numeric digits (0-9).
  /// - Stored verifier is protected using PBKDF2-HMAC-SHA256 with a 16-byte cryptographically secure salt.
  /// - Plaintext PIN is never stored or logged.
  /// - PIN is non-expiring (remains valid indefinitely until explicitly changed or cleared).
  /// - PIN alone cannot authorize remote requests (no remote tokens or credentials issued).
  Future<void> savePin(String pin) async {
    final isSixDigits = RegExp(r'^\d{6}$').hasMatch(pin);
    if (!isSixDigits) {
      throw ArgumentError('PIN must be exactly 6 numeric digits (0-9).');
    }

    // 1. Generate a new cryptographically secure 16-byte salt and derive verifier in Isolate
    final saltBytes = _generateSalt();
    final versionedHash = await _deriveVersionedHash(
      pin: pin,
      saltBytes: saltBytes,
      iterations: pbkdf2Iterations,
    );

    // 2. Persist combined salt+hash with a single write, then clear legacy salt key and lockout
    await _write(_keyPinHash, versionedHash);
    await _delete(_keyPinSalt);
    await _write(_keyFailedAttempts, '0');
    await _delete(_keyLockoutUntil);
  }

  /// Verifies the entered PIN against the stored hash.
  /// Returns [PinVerificationResult]: success, incorrect, lockedOut, or notEnrolled.
  Future<PinVerificationResult> verifyPin(String enteredPin) {
    return _withVerifyLock(() => _verifyPinSerialized(enteredPin));
  }

  Future<PinVerificationResult> _verifyPinSerialized(String enteredPin) async {
    final storedHash = await _read(_keyPinHash);
    if (storedHash == null) {
      return PinVerificationResult.notEnrolled;
    }

    final isV2 = isVersionedHash(storedHash);
    final parts = isV2 ? storedHash.split(':') : const <String>[];
    final needsLegacySalt = !isV2 || parts.length == 4;
    final legacySaltHex = needsLegacySalt ? await _read(_keyPinSalt) : null;
    if (needsLegacySalt && legacySaltHex == null) {
      return PinVerificationResult.notEnrolled;
    }

    // Check if device is in active 10-minute lockout window
    final remainingLockout = await getRemainingLockout();
    if (remainingLockout > Duration.zero) {
      return PinVerificationResult.lockedOut;
    }

    // If lockout window expired, automatically reset the failed attempts
    final attempts = await getFailedAttempts();
    if (attempts >= maxFailedAttempts) {
      await _write(_keyFailedAttempts, '0');
      await _delete(_keyLockoutUntil);
    }

    var isValid = false;
    var needsUpgrade = false;

    if (isV2) {
      final result = await _verifyVersionedHash(
        enteredPin: enteredPin,
        storedHash: storedHash,
        legacySaltHex: legacySaltHex,
      );
      if (result.isMalformed) {
        return PinVerificationResult.notEnrolled;
      }
      isValid = result.isValid;
      needsUpgrade = result.isValid && result.needsUpgrade;
    } else {
      final legacyHash = _hashLegacySha256(
        pin: enteredPin,
        saltHex: legacySaltHex!,
      );
      isValid = constantTimeEquals(legacyHash, storedHash);
      needsUpgrade = isValid;
    }

    if (isValid) {
      if (needsUpgrade) {
        final newSaltBytes = _generateSalt();
        final newVersionedHash = await _deriveVersionedHash(
          pin: enteredPin,
          saltBytes: newSaltBytes,
          iterations: pbkdf2Iterations,
        );
        await _write(_keyPinHash, newVersionedHash);
        await _delete(_keyPinSalt);
      }
      // Reset failed attempts and lockout on success
      await _write(_keyFailedAttempts, '0');
      await _delete(_keyLockoutUntil);
      return PinVerificationResult.success;
    } else {
      final currentAttempts = await getFailedAttempts();
      final newAttempts = currentAttempts + 1;
      await _write(_keyFailedAttempts, newAttempts.toString());
      if (newAttempts >= maxFailedAttempts) {
        final lockoutUntil = DateTime.now()
            .add(lockoutDuration)
            .toIso8601String();
        await _write(_keyLockoutUntil, lockoutUntil);
        return PinVerificationResult.lockedOut;
      }
      return PinVerificationResult.incorrect;
    }
  }

  /// Gets the remaining duration of the active lockout window, or Duration.zero if not locked out.
  Future<Duration> getRemainingLockout() async {
    final rawUntil = await _read(_keyLockoutUntil);
    if (rawUntil == null) return Duration.zero;

    final until = DateTime.tryParse(rawUntil);
    if (until == null) return Duration.zero;

    final remaining = until.difference(DateTime.now());
    return remaining.isNegative ? Duration.zero : remaining;
  }

  /// Gets current count of consecutive failed unlock attempts.
  Future<int> getFailedAttempts() async {
    final raw = await _read(_keyFailedAttempts);
    return raw == null ? 0 : int.tryParse(raw) ?? 0;
  }

  /// Clears the enrolled PIN and lockout status (e.g., after Supabase re-auth or logout).
  Future<void> clearPin() async {
    await _delete(_keyPinSalt);
    await _delete(_keyPinHash);
    await _delete(_keyFailedAttempts);
    await _delete(_keyLockoutUntil);
  }

  /// Resets lockout status and failed attempts count (e.g., after successful online re-authentication) (CT-016).
  Future<void> resetLockout() async {
    await _write(_keyFailedAttempts, '0');
    await _delete(_keyLockoutUntil);
  }

  /// Returns `true` when [storedHash] uses the versioned PBKDF2 format.
  static bool isVersionedHash(String storedHash) =>
      storedHash.startsWith('$_hashVersionPrefix:');

  /// Constant-time string comparison to prevent timing side-channel leaks.
  static bool constantTimeEquals(String a, String b) {
    final aBytes = utf8.encode(a);
    final bBytes = utf8.encode(b);
    final maxLen = aBytes.length > bBytes.length
        ? aBytes.length
        : bBytes.length;
    var diff = aBytes.length ^ bBytes.length;
    for (var i = 0; i < maxLen; i++) {
      final x = i < aBytes.length ? aBytes[i] : 0;
      final y = i < bBytes.length ? bBytes[i] : 0;
      diff |= x ^ y;
    }
    return diff == 0;
  }

  /// Computes PBKDF2-HMAC-SHA256 derived bytes (RFC 8018).
  static Uint8List pbkdf2HmacSha256({
    required List<int> passwordBytes,
    required List<int> saltBytes,
    required int iterations,
    int keyLengthBytes = _pbkdf2KeyLengthBytes,
  }) {
    const hashLen = 32; // SHA-256 digest length
    final blockCount = (keyLengthBytes + hashLen - 1) ~/ hashLen;
    final derivedKey = Uint8List(blockCount * hashLen);
    final hmac = Hmac(sha256, passwordBytes);
    final saltWithIndex = Uint8List(saltBytes.length + 4)..setAll(0, saltBytes);

    for (var block = 1; block <= blockCount; block++) {
      saltWithIndex[saltBytes.length] = (block >> 24) & 0xff;
      saltWithIndex[saltBytes.length + 1] = (block >> 16) & 0xff;
      saltWithIndex[saltBytes.length + 2] = (block >> 8) & 0xff;
      saltWithIndex[saltBytes.length + 3] = block & 0xff;

      var u = hmac.convert(saltWithIndex).bytes;
      final t = Uint8List.fromList(u);

      for (var round = 1; round < iterations; round++) {
        u = hmac.convert(u).bytes;
        for (var j = 0; j < hashLen; j++) {
          t[j] ^= u[j];
        }
      }

      derivedKey.setAll((block - 1) * hashLen, t);
    }

    return Uint8List.sublistView(derivedKey, 0, keyLengthBytes);
  }

  Uint8List _generateSalt() {
    final random = Random.secure();
    return Uint8List.fromList(
      List<int>.generate(_saltLengthBytes, (_) => random.nextInt(256)),
    );
  }

  Future<String> _deriveVersionedHash({
    required String pin,
    required Uint8List saltBytes,
    required int iterations,
  }) async {
    final passwordBytes = Uint8List.fromList(utf8.encode(pin));
    final saltCopy = Uint8List.fromList(saltBytes);
    const keyLength = _pbkdf2KeyLengthBytes;
    final derived = await Isolate.run(
      () => pbkdf2HmacSha256(
        passwordBytes: passwordBytes,
        saltBytes: saltCopy,
        iterations: iterations,
        keyLengthBytes: keyLength,
      ),
    );
    return '$_hashVersionPrefix:$iterations:${_toHex(saltBytes)}:${_toHex(derived)}';
  }

  Future<({bool isValid, bool needsUpgrade, bool isMalformed})>
  _verifyVersionedHash({
    required String enteredPin,
    required String storedHash,
    required String? legacySaltHex,
  }) async {
    final parts = storedHash.split(':');
    final isFivePart = parts.length == 5;
    final isFourPart = parts.length == 4;
    if ((!isFivePart && !isFourPart) ||
        '${parts[0]}:${parts[1]}' != _hashVersionPrefix) {
      return (isValid: false, needsUpgrade: false, isMalformed: true);
    }

    final iterations = int.tryParse(parts[2]);
    if (iterations == null ||
        iterations < minPbkdf2Iterations ||
        iterations > maxPbkdf2Iterations) {
      return (isValid: false, needsUpgrade: false, isMalformed: true);
    }

    final String saltHex;
    final String expectedHex;
    if (isFivePart) {
      saltHex = parts[3];
      expectedHex = parts[4];
      if (saltHex.isEmpty || _tryFromHex(saltHex) == null) {
        return (isValid: false, needsUpgrade: false, isMalformed: true);
      }
    } else {
      if (legacySaltHex == null || legacySaltHex.isEmpty) {
        return (isValid: false, needsUpgrade: false, isMalformed: true);
      }
      saltHex = legacySaltHex;
      expectedHex = parts[3];
    }

    if (expectedHex.isEmpty || _tryFromHex(expectedHex) == null) {
      return (isValid: false, needsUpgrade: false, isMalformed: true);
    }

    final passwordBytes = Uint8List.fromList(utf8.encode(enteredPin));
    final saltBytes = Uint8List.fromList(
      _tryFromHex(saltHex) ?? utf8.encode(saltHex),
    );
    const keyLength = _pbkdf2KeyLengthBytes;
    final computed = await Isolate.run(
      () => pbkdf2HmacSha256(
        passwordBytes: passwordBytes,
        saltBytes: saltBytes,
        iterations: iterations,
        keyLengthBytes: keyLength,
      ),
    );
    final isValid = constantTimeEquals(_toHex(computed), expectedHex);
    return (isValid: isValid, needsUpgrade: isFourPart, isMalformed: false);
  }

  /// Legacy SHA-256(salt + pin) verifier kept strictly for one-time migration.
  String _hashLegacySha256({required String pin, required String saltHex}) {
    final combined = utf8.encode('$saltHex:$pin');
    return sha256.convert(combined).toString();
  }

  Uint8List? _tryFromHex(String hex) {
    if (hex.length.isOdd) return null;
    final bytes = Uint8List(hex.length ~/ 2);
    for (var i = 0; i < bytes.length; i++) {
      final parsed = int.tryParse(hex.substring(i * 2, i * 2 + 2), radix: 16);
      if (parsed == null) return null;
      bytes[i] = parsed;
    }
    return bytes;
  }

  String _toHex(Uint8List bytes) =>
      bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
}

enum PinVerificationResult { success, incorrect, lockedOut, notEnrolled }
