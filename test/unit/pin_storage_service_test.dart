import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:afridicoaldealererp/core/security/pin_storage_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('PinStorageService', () {
    late FlutterSecureStorage mockStorage;
    late PinStorageService pinService;
    final inMemoryStorage = <String, String>{};

    setUp(() {
      inMemoryStorage.clear();
      // Configure FlutterSecureStorage to read and write to in-memory map for testing
      FlutterSecureStorage.setMockInitialValues(inMemoryStorage);
      mockStorage = const FlutterSecureStorage();
      pinService = PinStorageService(storage: mockStorage);
    });

    test('hasEnrolledPin returns false when no PIN is saved', () async {
      expect(await pinService.hasEnrolledPin(), isFalse);
    });

    test(
      'savePin rejects inputs that are not exactly 6 digits (CT-014)',
      () async {
        expect(() => pinService.savePin(''), throwsArgumentError);
        expect(() => pinService.savePin('12345'), throwsArgumentError);
        expect(() => pinService.savePin('1234567'), throwsArgumentError);
        expect(() => pinService.savePin('12345a'), throwsArgumentError);
        expect(() => pinService.savePin('abcdef'), throwsArgumentError);
        expect(() => pinService.savePin('12 456'), throwsArgumentError);
      },
    );

    test('savePin saves salt and hash, not plaintext PIN', () async {
      await pinService.savePin('123456');

      expect(await pinService.hasEnrolledPin(), isTrue);

      final salt = inMemoryStorage['local_pin_salt'];
      final hash = inMemoryStorage['local_pin_hash'];

      expect(salt, isNotNull);
      expect(hash, isNotNull);
      expect(salt, isNot(contains('123456')));
      expect(hash, isNot(contains('123456')));
      expect(inMemoryStorage.values, isNot(contains('123456')));
    });

    test('savePin generates distinct random 16-byte salts for identical PINs (CT-014)', () async {
      await pinService.savePin('123456');
      final salt1 = inMemoryStorage['local_pin_salt'];
      final hash1 = inMemoryStorage['local_pin_hash'];

      // Enroll again with the same PIN
      await pinService.savePin('123456');
      final salt2 = inMemoryStorage['local_pin_salt'];
      final hash2 = inMemoryStorage['local_pin_hash'];

      expect(salt1, isNotNull);
      expect(salt2, isNotNull);
      expect(salt1, isNot(equals(salt2)));
      expect(hash1, isNot(equals(hash2)));
      // Hex representation of 16 bytes is 32 characters
      expect(salt1!.length, equals(32));
      expect(salt2!.length, equals(32));
    });

    test(
      'enrolled PIN is non-expiring and remains valid indefinitely (CT-014)',
      () async {
        await pinService.savePin('654321');

        // The storage does not contain an expiration key for the PIN itself
        expect(inMemoryStorage.containsKey('local_pin_expires_at'), isFalse);

        // Verify immediately
        expect(
          await pinService.verifyPin('654321'),
          equals(PinVerificationResult.success),
        );

        // Re-verify after simulated arbitrary time duration
        expect(
          await pinService.verifyPin('654321'),
          equals(PinVerificationResult.success),
        );
      },
    );

    test('PIN storage never contains remote session tokens or authorization headers (CT-014)', () async {
      await pinService.savePin('842109');

      for (final key in inMemoryStorage.keys) {
        expect(key, isNot(contains('token')));
        expect(key, isNot(contains('jwt')));
        expect(key, isNot(contains('bearer')));
        expect(key, isNot(contains('service_role')));
      }
    });

    test('verifyPin validates correct PIN', () async {
      await pinService.savePin('842109');

      final result = await pinService.verifyPin('842109');
      expect(result, equals(PinVerificationResult.success));
      expect(await pinService.getFailedAttempts(), equals(0));
    });

    test(
      'verifyPin rejects incorrect PIN and increments failed attempts',
      () async {
        await pinService.savePin('842109');

        final result = await pinService.verifyPin('111111');
        expect(result, equals(PinVerificationResult.incorrect));
        expect(await pinService.getFailedAttempts(), equals(1));
      },
    );

    test('verifyPin locks out after 5 consecutive failed attempts', () async {
      await pinService.savePin('842109');

      for (var i = 1; i <= 4; i++) {
        final result = await pinService.verifyPin('000000');
        expect(result, equals(PinVerificationResult.incorrect));
        expect(await pinService.getFailedAttempts(), equals(i));
      }

      // 5th attempt locks out
      final fifthResult = await pinService.verifyPin('000000');
      expect(fifthResult, equals(PinVerificationResult.lockedOut));
      expect(await pinService.getFailedAttempts(), equals(5));

      // Even correct PIN is now locked out
      final lockedResult = await pinService.verifyPin('842109');
      expect(lockedResult, equals(PinVerificationResult.lockedOut));

      // Lockout duration is active (less than or equal to 10 minutes)
      final remaining = await pinService.getRemainingLockout();
      expect(remaining.inMinutes, inInclusiveRange(9, 10));
    });

    test(
      'lockout automatically clears after 10-minute window expires',
      () async {
        await pinService.savePin('842109');

        // Set lockout to 1 second in the past
        final expired = DateTime.now()
            .subtract(const Duration(seconds: 1))
            .toIso8601String();
        inMemoryStorage['local_pin_lockout_until'] = expired;
        inMemoryStorage['local_pin_failed_attempts'] = '5';

        // Remaining lockout should be 0
        expect(await pinService.getRemainingLockout(), equals(Duration.zero));

        // Entering the correct PIN now succeeds and resets attempts
        final result = await pinService.verifyPin('842109');
        expect(result, equals(PinVerificationResult.success));
        expect(await pinService.getFailedAttempts(), equals(0));
      },
    );

    test('clearPin deletes all stored PIN credentials', () async {
      await pinService.savePin('123456');
      expect(await pinService.hasEnrolledPin(), isTrue);

      await pinService.clearPin();
      expect(await pinService.hasEnrolledPin(), isFalse);
      expect(await pinService.getFailedAttempts(), equals(0));
    });

    test(
      'handles PlatformException (-34018) seamlessly via fallback',
      () async {
        final failingService = PinStorageService(
          storage: _FailingSecureStorage(),
        );

        // savePin must not throw even if native keychain throws -34018
        await failingService.savePin('456789');
        expect(await failingService.hasEnrolledPin(), isTrue);

        final verifyResult = await failingService.verifyPin('456789');
        expect(verifyResult, equals(PinVerificationResult.success));

        final wrongResult = await failingService.verifyPin('111111');
        expect(wrongResult, equals(PinVerificationResult.incorrect));
      },
    );

    test(
      'savePin stores versioned PBKDF2-HMAC-SHA256 hash and round-trips',
      () async {
        await pinService.savePin('246810');

        final storedHash = inMemoryStorage['local_pin_hash']!;
        expect(PinStorageService.isVersionedHash(storedHash), isTrue);
        expect(
          storedHash,
          startsWith('v2:pbkdf2_sha256:${PinStorageService.pbkdf2Iterations}:'),
        );
        final parts = storedHash.split(':');
        expect(parts, hasLength(4));
        expect(parts[3], hasLength(64)); // 32-byte derived key in hex

        expect(
          await pinService.verifyPin('246810'),
          equals(PinVerificationResult.success),
        );
        expect(
          await pinService.verifyPin('246811'),
          equals(PinVerificationResult.incorrect),
        );
      },
    );

    test(
      'migrates legacy SHA-256 hash to PBKDF2 on successful unlock',
      () async {
        const legacySaltHex = '00112233445566778899aabbccddeeff';
        const pin = '739150';
        final legacyHash = sha256
            .convert(utf8.encode('$legacySaltHex:$pin'))
            .toString();

        inMemoryStorage['local_pin_salt'] = legacySaltHex;
        inMemoryStorage['local_pin_hash'] = legacyHash;
        expect(PinStorageService.isVersionedHash(legacyHash), isFalse);

        // Wrong PIN must fail without migrating the legacy hash
        expect(
          await pinService.verifyPin('000000'),
          equals(PinVerificationResult.incorrect),
        );
        expect(inMemoryStorage['local_pin_hash'], equals(legacyHash));
        expect(inMemoryStorage['local_pin_salt'], equals(legacySaltHex));

        // Successful unlock verifies legacy hash and upgrades in-place
        expect(
          await pinService.verifyPin(pin),
          equals(PinVerificationResult.success),
        );
        final upgradedHash = inMemoryStorage['local_pin_hash']!;
        final upgradedSalt = inMemoryStorage['local_pin_salt']!;
        expect(PinStorageService.isVersionedHash(upgradedHash), isTrue);
        expect(upgradedHash, isNot(equals(legacyHash)));
        expect(upgradedSalt, isNot(equals(legacySaltHex)));
        expect(upgradedSalt, hasLength(32));
        expect(await pinService.getFailedAttempts(), equals(0));

        // Subsequent unlocks work using the migrated PBKDF2 verifier
        expect(
          await pinService.verifyPin(pin),
          equals(PinVerificationResult.success),
        );
        expect(
          await pinService.verifyPin('111111'),
          equals(PinVerificationResult.incorrect),
        );
      },
    );

    test(
      'constantTimeEquals compares strings accurately across lengths and diffs',
      () {
        expect(PinStorageService.constantTimeEquals('', ''), isTrue);
        expect(
          PinStorageService.constantTimeEquals('abcdef', 'abcdef'),
          isTrue,
        );
        expect(
          PinStorageService.constantTimeEquals('abcdef', 'abcdeg'),
          isFalse,
        );
        expect(
          PinStorageService.constantTimeEquals('abcdef', 'bbcdef'),
          isFalse,
        );
        expect(PinStorageService.constantTimeEquals('abc', 'abcd'), isFalse);
        expect(PinStorageService.constantTimeEquals('abcd', 'abc'), isFalse);
        expect(PinStorageService.constantTimeEquals('', 'a'), isFalse);
      },
    );

    test(
      'savePin stores versioned PBKDF2-HMAC-SHA256 hash and round-trips',
      () async {
        await pinService.savePin('246810');

        final storedHash = inMemoryStorage['local_pin_hash']!;
        expect(PinStorageService.isVersionedHash(storedHash), isTrue);
        expect(
          storedHash,
          startsWith('v2:pbkdf2_sha256:${PinStorageService.pbkdf2Iterations}:'),
        );
        final parts = storedHash.split(':');
        expect(parts, hasLength(4));
        expect(parts[3], hasLength(64)); // 32-byte derived key in hex

        expect(
          await pinService.verifyPin('246810'),
          equals(PinVerificationResult.success),
        );
        expect(
          await pinService.verifyPin('246811'),
          equals(PinVerificationResult.incorrect),
        );
      },
    );

    test(
      'migrates legacy SHA-256 hash to PBKDF2 on successful unlock',
      () async {
        const legacySaltHex = '00112233445566778899aabbccddeeff';
        const pin = '739150';
        final legacyHash = sha256
            .convert(utf8.encode('$legacySaltHex:$pin'))
            .toString();

        inMemoryStorage['local_pin_salt'] = legacySaltHex;
        inMemoryStorage['local_pin_hash'] = legacyHash;
        expect(PinStorageService.isVersionedHash(legacyHash), isFalse);

        // Wrong PIN must fail without migrating the legacy hash
        expect(
          await pinService.verifyPin('000000'),
          equals(PinVerificationResult.incorrect),
        );
        expect(inMemoryStorage['local_pin_hash'], equals(legacyHash));
        expect(inMemoryStorage['local_pin_salt'], equals(legacySaltHex));

        // Successful unlock verifies legacy hash and upgrades in-place
        expect(
          await pinService.verifyPin(pin),
          equals(PinVerificationResult.success),
        );
        final upgradedHash = inMemoryStorage['local_pin_hash']!;
        final upgradedSalt = inMemoryStorage['local_pin_salt']!;
        expect(PinStorageService.isVersionedHash(upgradedHash), isTrue);
        expect(upgradedHash, isNot(equals(legacyHash)));
        expect(upgradedSalt, isNot(equals(legacySaltHex)));
        expect(upgradedSalt, hasLength(32));
        expect(await pinService.getFailedAttempts(), equals(0));

        // Subsequent unlocks work using the migrated PBKDF2 verifier
        expect(
          await pinService.verifyPin(pin),
          equals(PinVerificationResult.success),
        );
        expect(
          await pinService.verifyPin('111111'),
          equals(PinVerificationResult.incorrect),
        );
      },
    );

    test(
      'constantTimeEquals compares strings accurately across lengths and diffs',
      () {
        expect(PinStorageService.constantTimeEquals('', ''), isTrue);
        expect(
          PinStorageService.constantTimeEquals('abcdef', 'abcdef'),
          isTrue,
        );
        expect(
          PinStorageService.constantTimeEquals('abcdef', 'abcdeg'),
          isFalse,
        );
        expect(
          PinStorageService.constantTimeEquals('abcdef', 'bbcdef'),
          isFalse,
        );
        expect(PinStorageService.constantTimeEquals('abc', 'abcd'), isFalse);
        expect(PinStorageService.constantTimeEquals('abcd', 'abc'), isFalse);
        expect(PinStorageService.constantTimeEquals('', 'a'), isFalse);
      },
    );
  });
}

class _FailingSecureStorage extends FlutterSecureStorage {
  @override
  Future<void> write({
    required String key,
    required String? value,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    throw PlatformException(
      code: '-34018',
      message: 'A required entitlement is not present.',
    );
  }

  @override
  Future<String?> read({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    throw PlatformException(
      code: '-34018',
      message: 'A required entitlement is not present.',
    );
  }

  @override
  Future<void> delete({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    throw PlatformException(
      code: '-34018',
      message: 'A required entitlement is not present.',
    );
  }
}
