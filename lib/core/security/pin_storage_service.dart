import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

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
      : _storage = storage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(resetOnError: true),
              mOptions: MacOsOptions(
                accessibility: KeychainAccessibility.first_unlock,
                usesDataProtectionKeychain: false,
              ),
            );

  final FlutterSecureStorage _storage;

  static const String _keyPinSalt = 'local_pin_salt';
  static const String _keyPinHash = 'local_pin_hash';
  static const String _keyFailedAttempts = 'local_pin_failed_attempts';
  static const String _keyLockoutUntil = 'local_pin_lockout_until';
  static const int maxFailedAttempts = 5;
  static const Duration lockoutDuration = Duration(minutes: 10);

  /// Checks if a PIN has been enrolled on this device.
  Future<bool> hasEnrolledPin() async {
    final hash = await _storage.read(key: _keyPinHash);
    return hash != null && hash.isNotEmpty;
  }

  /// Sets up a new 6-digit PIN.
  /// Generates a random salt and stores SHA-256(salt + pin) into secure storage.
  Future<void> savePin(String pin) async {
    if (pin.length != 6) {
      throw ArgumentError('PIN must be exactly 6 digits.');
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
    await _storage.write(key: _keyPinSalt, value: saltHex);
    await _storage.write(key: _keyPinHash, value: pinHashHex);
    await _storage.write(key: _keyFailedAttempts, value: '0');
    await _storage.delete(key: _keyLockoutUntil);
  }

  /// Verifies the entered PIN against the stored hash.
  /// Returns [PinVerificationResult]: success, incorrect, or lockedOut.
  Future<PinVerificationResult> verifyPin(String enteredPin) async {
    final saltHex = await _storage.read(key: _keyPinSalt);
    final storedHash = await _storage.read(key: _keyPinHash);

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
      await _storage.write(key: _keyFailedAttempts, value: '0');
      await _storage.delete(key: _keyLockoutUntil);
    }

    final computedHash = _hashPinWithSalt(pin: enteredPin, saltHex: saltHex);

    if (computedHash == storedHash) {
      // Reset failed attempts and lockout on success
      await _storage.write(key: _keyFailedAttempts, value: '0');
      await _storage.delete(key: _keyLockoutUntil);
      return PinVerificationResult.success;
    } else {
      final currentAttempts = await getFailedAttempts();
      final newAttempts = currentAttempts + 1;
      await _storage.write(key: _keyFailedAttempts, value: newAttempts.toString());
      if (newAttempts >= maxFailedAttempts) {
        final lockoutUntil = DateTime.now().add(lockoutDuration).toIso8601String();
        await _storage.write(key: _keyLockoutUntil, value: lockoutUntil);
        return PinVerificationResult.lockedOut;
      }
      return PinVerificationResult.incorrect;
    }
  }

  /// Gets the remaining duration of the active lockout window, or Duration.zero if not locked out.
  Future<Duration> getRemainingLockout() async {
    final rawUntil = await _storage.read(key: _keyLockoutUntil);
    if (rawUntil == null) return Duration.zero;

    final until = DateTime.tryParse(rawUntil);
    if (until == null) return Duration.zero;

    final remaining = until.difference(DateTime.now());
    return remaining.isNegative ? Duration.zero : remaining;
  }

  /// Gets current count of consecutive failed unlock attempts.
  Future<int> getFailedAttempts() async {
    final raw = await _storage.read(key: _keyFailedAttempts);
    return raw == null ? 0 : int.tryParse(raw) ?? 0;
  }

  /// Clears the enrolled PIN and lockout status (e.g., after Supabase re-auth or logout).
  Future<void> clearPin() async {
    await _storage.delete(key: _keyPinSalt);
    await _storage.delete(key: _keyPinHash);
    await _storage.delete(key: _keyFailedAttempts);
    await _storage.delete(key: _keyLockoutUntil);
  }

  /// Hashes PIN with salt using SHA-256.
  String _hashPinWithSalt({required String pin, required String saltHex}) {
    final combined = utf8.encode('$saltHex:$pin');
    return sha256.convert(combined).toString();
  }

  String _toHex(Uint8List bytes) =>
      bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
}

enum PinVerificationResult {
  success,
  incorrect,
  lockedOut,
  notEnrolled,
}
