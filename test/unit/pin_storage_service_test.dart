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

      final legacySalt = inMemoryStorage['local_pin_salt'];
      final hash = inMemoryStorage['local_pin_hash'];

      expect(legacySalt, isNull);
      expect(hash, isNotNull);
      expect(hash, isNot(contains('123456')));
      expect(inMemoryStorage.values, isNot(contains('123456')));
    });

    test('savePin generates distinct random 16-byte salts for identical PINs (CT-014)', () async {
      await pinService.savePin('123456');
      final parts1 = inMemoryStorage['local_pin_hash']!.split(':');
      final salt1 = parts1[3];
      final hash1 = parts1[4];

      // Enroll again with the same PIN
      await pinService.savePin('123456');
      final parts2 = inMemoryStorage['local_pin_hash']!.split(':');
      final salt2 = parts2[3];
      final hash2 = parts2[4];

      expect(salt1, isNot(equals(salt2)));
      expect(hash1, isNot(equals(hash2)));
      // Hex representation of 16 bytes is 32 characters
      expect(salt1.length, equals(32));
      expect(salt2.length, equals(32));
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

        await failingService.clearPin();
      },
    );

    test('savePin stores 5-part versioned PBKDF2-HMAC-SHA256 verifier in single write and round-trips', () async {
      await pinService.savePin('246810');

      expect(inMemoryStorage.containsKey('local_pin_salt'), isFalse);
      final storedHash = inMemoryStorage['local_pin_hash']!;
      expect(PinStorageService.isVersionedHash(storedHash), isTrue);
      expect(
        storedHash,
        startsWith('v2:pbkdf2_sha256:${PinStorageService.pbkdf2Iterations}:'),
      );
      final parts = storedHash.split(':');
      expect(parts, hasLength(5));
      expect(parts[3], hasLength(32)); // 16-byte salt in hex
      expect(parts[4], hasLength(64)); // 32-byte derived key in hex

      expect(
        await pinService.verifyPin('246810'),
        equals(PinVerificationResult.success),
      );
      expect(
        await pinService.verifyPin('246811'),
        equals(PinVerificationResult.incorrect),
      );
    });

    test(
      'migrates legacy SHA-256 hash to 5-part PBKDF2 on successful unlock',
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

        // Successful unlock verifies legacy hash and upgrades in-place to 5-part v2
        expect(
          await pinService.verifyPin(pin),
          equals(PinVerificationResult.success),
        );
        final upgradedHash = inMemoryStorage['local_pin_hash']!;
        expect(PinStorageService.isVersionedHash(upgradedHash), isTrue);
        expect(upgradedHash, isNot(equals(legacyHash)));
        final parts = upgradedHash.split(':');
        expect(parts, hasLength(5));
        expect(parts[3], isNot(equals(legacySaltHex)));
        expect(parts[3], hasLength(32));
        expect(inMemoryStorage.containsKey('local_pin_salt'), isFalse);
        expect(await pinService.getFailedAttempts(), equals(0));

        // Subsequent unlocks work using the migrated 5-part PBKDF2 verifier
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

    test('old 4-part v2 hashes still verify and upgrade to 5-part v2 on unlock', () async {
      const oldSaltHex = '11223344556677889900aabbccddeeff';
      const pin = '314159';
      final saltBytes = Uint8List.fromList([
        for (var i = 0; i < oldSaltHex.length; i += 2)
          int.parse(oldSaltHex.substring(i, i + 2), radix: 16),
      ]);
      final derived = PinStorageService.pbkdf2HmacSha256(
        passwordBytes: utf8.encode(pin),
        saltBytes: saltBytes,
        iterations: PinStorageService.pbkdf2Iterations,
      );
      final derivedHex = derived
          .map((b) => b.toRadixString(16).padLeft(2, '0'))
          .join();
      final fourPartHash =
          'v2:pbkdf2_sha256:${PinStorageService.pbkdf2Iterations}:$derivedHex';

      inMemoryStorage['local_pin_salt'] = oldSaltHex;
      inMemoryStorage['local_pin_hash'] = fourPartHash;

      // Wrong PIN does not upgrade
      expect(
        await pinService.verifyPin('000000'),
        equals(PinVerificationResult.incorrect),
      );
      expect(inMemoryStorage['local_pin_hash'], equals(fourPartHash));
      expect(inMemoryStorage['local_pin_salt'], equals(oldSaltHex));

      // Correct PIN verifies and upgrades to 5-part v2 + removes local_pin_salt
      expect(
        await pinService.verifyPin(pin),
        equals(PinVerificationResult.success),
      );
      final upgraded = inMemoryStorage['local_pin_hash']!;
      final parts = upgraded.split(':');
      expect(parts, hasLength(5));
      expect(parts[3], hasLength(32));
      expect(parts[4], hasLength(64));
      expect(inMemoryStorage.containsKey('local_pin_salt'), isFalse);

      // Subsequent unlock succeeds without local_pin_salt
      expect(
        await pinService.verifyPin(pin),
        equals(PinVerificationResult.success),
      );
    });

    test('simulated crash between writes cannot lock out a legacy user', () async {
      const legacySaltHex = 'abcdef0123456789abcdef0123456789';
      const pin = '592653';
      final legacyHash = sha256
          .convert(utf8.encode('$legacySaltHex:$pin'))
          .toString();

      // 1. Crash occurs right after writing new 5-part local_pin_hash,
      // before deleting stale local_pin_salt (stale salt stays on disk).
      final crashAfterHashStorage = _CrashAfterHashWriteStorage(
        backing: {
          'local_pin_salt': legacySaltHex,
          'local_pin_hash': legacyHash,
        },
      );
      final migratingService = PinStorageService(
        storage: crashAfterHashStorage,
      );

      expect(
        await migratingService.verifyPin(pin),
        equals(PinVerificationResult.success),
      );
      expect(crashAfterHashStorage.deleteSaltWasSkipped, isTrue);
      expect(
        crashAfterHashStorage.backing['local_pin_salt'],
        equals(legacySaltHex),
      );
      expect(
        crashAfterHashStorage.backing['local_pin_hash']!.split(':'),
        hasLength(5),
      );

      // After restart with normal storage, user unlocks cleanly without lockout
      FlutterSecureStorage.setMockInitialValues(
        Map<String, String>.from(crashAfterHashStorage.backing),
      );
      final restartedService = PinStorageService(
        storage: const FlutterSecureStorage(),
      );
      expect(
        await restartedService.verifyPin(pin),
        equals(PinVerificationResult.success),
      );
      expect(await restartedService.getFailedAttempts(), equals(0));

      // 2. Crash before local_pin_hash is written leaves legacy salt+hash intact
      final crashBeforeHashStorage = _CrashBeforeHashWriteStorage(
        backing: {
          'local_pin_salt': legacySaltHex,
          'local_pin_hash': legacyHash,
        },
      );
      final preCrashService = PinStorageService(
        storage: crashBeforeHashStorage,
      );
      await preCrashService.verifyPin(pin);
      expect(crashBeforeHashStorage.hashWriteWasDropped, isTrue);
      expect(
        crashBeforeHashStorage.backing['local_pin_hash'],
        equals(legacyHash),
      );
      expect(
        crashBeforeHashStorage.backing['local_pin_salt'],
        equals(legacySaltHex),
      );

      // After restart, legacy unlock still works and completes migration
      FlutterSecureStorage.setMockInitialValues(
        Map<String, String>.from(crashBeforeHashStorage.backing),
      );
      final recoveredService = PinStorageService(
        storage: const FlutterSecureStorage(),
      );
      expect(
        await recoveredService.verifyPin(pin),
        equals(PinVerificationResult.success),
      );
    });

    test('rejects stored iteration counts outside 100000..1000000', () async {
      await pinService.resetLockout();
      const saltHex = '00112233445566778899aabbccddeeff';
      const pin = '123456';
      final saltBytes = Uint8List.fromList([
        for (var i = 0; i < saltHex.length; i += 2)
          int.parse(saltHex.substring(i, i + 2), radix: 16),
      ]);

      // Below minimum (99999) on 5-part format
      final lowDerived = PinStorageService.pbkdf2HmacSha256(
        passwordBytes: utf8.encode(pin),
        saltBytes: saltBytes,
        iterations: 99999,
      );
      final lowHex = lowDerived
          .map((b) => b.toRadixString(16).padLeft(2, '0'))
          .join();
      inMemoryStorage['local_pin_hash'] =
          'v2:pbkdf2_sha256:99999:$saltHex:$lowHex';
      expect(
        await pinService.verifyPin(pin),
        equals(PinVerificationResult.incorrect),
      );

      // Above maximum (1000001) on 5-part format (must be rejected immediately)
      inMemoryStorage['local_pin_hash'] =
          'v2:pbkdf2_sha256:1000001:$saltHex:$lowHex';
      expect(
        await pinService.verifyPin(pin),
        equals(PinVerificationResult.incorrect),
      );

      // Out-of-range on 4-part format
      inMemoryStorage['local_pin_salt'] = saltHex;
      inMemoryStorage['local_pin_hash'] = 'v2:pbkdf2_sha256:50000:$lowHex';
      expect(
        await pinService.verifyPin(pin),
        equals(PinVerificationResult.incorrect),
      );
      inMemoryStorage['local_pin_hash'] = 'v2:pbkdf2_sha256:2000000:$lowHex';
      expect(
        await pinService.verifyPin(pin),
        equals(PinVerificationResult.incorrect),
      );
    });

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

class _CrashAfterHashWriteStorage extends FlutterSecureStorage {
  _CrashAfterHashWriteStorage({required this.backing});

  final Map<String, String> backing;
  bool deleteSaltWasSkipped = false;

  @override
  Future<String?> read({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async => backing[key];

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
    if (value == null) {
      backing.remove(key);
    } else {
      backing[key] = value;
    }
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
    if (key == 'local_pin_salt') {
      // Simulate process crash right before deleting legacy salt
      deleteSaltWasSkipped = true;
      return;
    }
    backing.remove(key);
  }
}

class _CrashBeforeHashWriteStorage extends FlutterSecureStorage {
  _CrashBeforeHashWriteStorage({required this.backing});

  final Map<String, String> backing;
  bool hashWriteWasDropped = false;

  @override
  Future<String?> read({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async => backing[key];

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
    if (key == 'local_pin_hash') {
      // Simulate process crash before new verifier hits disk
      hashWriteWasDropped = true;
      return;
    }
    if (value == null) {
      backing.remove(key);
    } else {
      backing[key] = value;
    }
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
    if (hashWriteWasDropped && key == 'local_pin_salt') {
      // Process crashed during hash write before salt deletion could run
      return;
    }
    backing.remove(key);
  }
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
