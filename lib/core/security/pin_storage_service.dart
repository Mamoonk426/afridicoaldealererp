import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'security_log_sanitizer.dart';

/// Manages local device PIN storage with cryptographic salting and hashing.
///
/// How the salt works:
/// - During PIN setup/enrollment, a cryptographically secure random 16-byte salt
///   is generated once.
/// - The hash is computed as: SHA-256(salt + pin).
/// - Both the salt (hex-encoded) and the hash (hex-encoded) are saved in
///   the OS Keychain / Keystore / DPAPI via [FlutterSecureStorage].
/// - The salt does NOT change randomly on each verification. It remains fixed
///   for this enrolled PIN until the user enrolls a new PIN or resets it.
/// - During unlock/verification, the saved salt is retrieved from secure storage,
///   combined with the entered PIN, and hashed. If the result matches the stored
///   hash, the PIN is valid.
class PinStorageService {
  PinStorageService({FlutterSecureStorage? storage})
    : _storage =
          storage ??
          const FlutterSecureStorage(
            aOptions: AndroidOptions(resetOnError: true),
            mOptions: MacOsOptions(usesDataProtectionKeychain: false),
          );

  final FlutterSecureStorage _storage;

  /// In-memory fallback in case the host environment restricts native keychain operations.
  static final Map<String, String> _memoryFallback = {};

  static const String _keyPinSalt = 'local_pin_salt';
  static const String _keyPinHash = 'local_pin_hash';
  static const String _keyFailedAttempts = 'local_pin_failed_attempts';
  static const String _keyLockoutUntil = 'local_pin_lockout_until';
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
    } on PlatformException catch (_) {
      // ignore
    } catch (_) {
      // ignore
    }
    _memoryFallback.remove(key);
  }

  /// Checks if a PIN has been enrolled on this device.
  Future<bool> hasEnrolledPin() async {
    final hash = await _read(_keyPinHash);
    return hash != null && hash.isNotEmpty;
  }

  /// Sets up a new 6-digit PIN.
  /// Generates a random salt and stores SHA-256(salt + pin) into secure storage.
  ///
  /// Invariants (CT-014 / SEC-AUTH-02):
  /// - PIN must be exactly 6 numeric digits (0-9).
  /// - Stored verifier is protected using SHA-256 with a 16-byte cryptographically secure salt.
  /// - Plaintext PIN is never stored or logged.
  /// - PIN is non-expiring (remains valid indefinitely until explicitly changed or cleared).
  /// - PIN alone cannot authorize remote requests (no remote tokens or credentials issued).
  Future<void> savePin(String pin) async {
    final isSixDigits = RegExp(r'^\d{6}$').hasMatch(pin);
    if (!isSixDigits) {
      throw ArgumentError('PIN must be exactly 6 numeric digits (0-9).');
    }

    // 1. Generate a new cryptographically secure 16-byte salt
    final random = Random.secure();
    final saltBytes = Uint8List.fromList(
      List<int>.generate(16, (_) => random.nextInt(256)),
    );
    final saltHex = _toHex(saltBytes);

    // 2. Compute SHA-256(salt + pin)
    final pinHashHex = _hashPinWithSalt(pin: pin, saltHex: saltHex);

    // 3. Persist salt, hash, and reset failed attempts counter and lockout
    await _write(_keyPinSalt, saltHex);
    await _write(_keyPinHash, pinHashHex);
    await _write(_keyFailedAttempts, '0');
    await _delete(_keyLockoutUntil);
  }

  /// Verifies the entered PIN against the stored hash.
  /// Returns [PinVerificationResult]: success, incorrect, or lockedOut.
  Future<PinVerificationResult> verifyPin(String enteredPin) async {
    final saltHex = await _read(_keyPinSalt);
    final storedHash = await _read(_keyPinHash);

    if (saltHex == null || storedHash == null) {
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

    final computedHash = _hashPinWithSalt(pin: enteredPin, saltHex: saltHex);

    if (computedHash == storedHash) {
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

  /// Hashes PIN with salt using SHA-256.
  String _hashPinWithSalt({required String pin, required String saltHex}) {
    final combined = utf8.encode('$saltHex:$pin');
    return sha256.convert(combined).toString();
  }

  String _toHex(Uint8List bytes) =>
      bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
}

enum PinVerificationResult { success, incorrect, lockedOut, notEnrolled }
