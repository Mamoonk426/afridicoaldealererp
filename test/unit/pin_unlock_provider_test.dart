import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:afridicoaldealererp/core/security/pin_storage_service.dart';
import 'package:afridicoaldealererp/features/authentication/providers/pin_setup_provider.dart';
import 'package:afridicoaldealererp/features/authentication/providers/pin_unlock_provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('PinUnlockProvider', () {
    late ProviderContainer container;
    final inMemoryStorage = <String, String>{};

    setUp(() async {
      inMemoryStorage.clear();
      FlutterSecureStorage.setMockInitialValues(inMemoryStorage);
      final mockStorage = const FlutterSecureStorage();
      final pinService = PinStorageService(storage: mockStorage);

      // Enroll initial PIN
      await pinService.savePin('654321');

      container = ProviderContainer(
        overrides: [
          pinStorageServiceProvider.overrideWithValue(pinService),
        ],
      );
    });

    tearDown(() {
      container.dispose();
    });

    test('addDigit appends digits up to 6', () {
      final notifier = container.read(pinUnlockProvider.notifier);
      for (var i = 1; i <= 8; i++) {
        notifier.addDigit(i.toString());
      }
      expect(container.read(pinUnlockProvider).enteredPin, equals('123456'));
    });

    test('removeDigit deletes last digit and clear resets it', () {
      final notifier = container.read(pinUnlockProvider.notifier);
      notifier.addDigit('1');
      notifier.addDigit('2');
      expect(container.read(pinUnlockProvider).enteredPin, equals('12'));

      notifier.removeDigit();
      expect(container.read(pinUnlockProvider).enteredPin, equals('1'));

      notifier.clear();
      expect(container.read(pinUnlockProvider).enteredPin, isEmpty);
    });

    test('verify with correct PIN returns success and resets state', () async {
      final notifier = container.read(pinUnlockProvider.notifier);
      for (final ch in '654321'.split('')) {
        notifier.addDigit(ch);
      }

      final result = await notifier.verify();
      expect(result, equals(PinVerificationResult.success));
      expect(container.read(pinUnlockProvider).enteredPin, isEmpty);
      expect(container.read(pinUnlockProvider).failedAttempts, equals(0));
    });

    test('verify with wrong PIN increments attempts and shows error', () async {
      final notifier = container.read(pinUnlockProvider.notifier);
      for (final ch in '000000'.split('')) {
        notifier.addDigit(ch);
      }

      final result = await notifier.verify();
      expect(result, equals(PinVerificationResult.incorrect));
      expect(container.read(pinUnlockProvider).failedAttempts, equals(1));
      expect(
        container.read(pinUnlockProvider).errorMessage,
        contains('4 attempts remaining'),
      );
    });
  });
}
