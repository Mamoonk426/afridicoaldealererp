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

    test('verifyPin validates correct PIN', () async {
      await pinService.savePin('842109');

      final result = await pinService.verifyPin('842109');
      expect(result, equals(PinVerificationResult.success));
      expect(await pinService.getFailedAttempts(), equals(0));
    });

    test('verifyPin rejects incorrect PIN and increments failed attempts', () async {
      await pinService.savePin('842109');

      final result = await pinService.verifyPin('111111');
      expect(result, equals(PinVerificationResult.incorrect));
      expect(await pinService.getFailedAttempts(), equals(1));
    });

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

    test('lockout automatically clears after 10-minute window expires', () async {
      await pinService.savePin('842109');

      // Set lockout to 1 second in the past
      final expired = DateTime.now().subtract(const Duration(seconds: 1)).toIso8601String();
      inMemoryStorage['local_pin_lockout_until'] = expired;
      inMemoryStorage['local_pin_failed_attempts'] = '5';

      // Remaining lockout should be 0
      expect(await pinService.getRemainingLockout(), equals(Duration.zero));

      // Entering the correct PIN now succeeds and resets attempts
      final result = await pinService.verifyPin('842109');
      expect(result, equals(PinVerificationResult.success));
      expect(await pinService.getFailedAttempts(), equals(0));
    });

    test('clearPin deletes all stored PIN credentials', () async {
      await pinService.savePin('123456');
      expect(await pinService.hasEnrolledPin(), isTrue);

      await pinService.clearPin();
      expect(await pinService.hasEnrolledPin(), isFalse);
      expect(await pinService.getFailedAttempts(), equals(0));
    });

    test('handles PlatformException (-34018) seamlessly via fallback', () async {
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
    });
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
