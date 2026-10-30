import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:afridicoaldealererp/core/security/pin_storage_service.dart';
import 'package:afridicoaldealererp/features/authentication/providers/auth_state_provider.dart';
import 'package:afridicoaldealererp/features/authentication/providers/pin_setup_provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('PinSetupProvider', () {
    late ProviderContainer container;
    final inMemoryStorage = <String, String>{};

    setUp(() {
      inMemoryStorage.clear();
      FlutterSecureStorage.setMockInitialValues(inMemoryStorage);
      final mockStorage = const FlutterSecureStorage();
      final pinService = PinStorageService(storage: mockStorage);

      container = ProviderContainer(
        overrides: [
          pinStorageServiceProvider.overrideWithValue(pinService),
        ],
      );
    });

    tearDown(() {
      container.dispose();
    });

    test('initial state has empty pins and is not valid', () {
      final state = container.read(pinSetupProvider);
      expect(state.createPin, isEmpty);
      expect(state.confirmPin, isEmpty);
      expect(state.isValid, isFalse);
      expect(state.isSaving, isFalse);
      expect(state.errorMessage, isNull);
    });

    test('isValid is true only when both pins are 6 digits and match', () {
      final notifier = container.read(pinSetupProvider.notifier);

      notifier.setCreatePin('12345');
      notifier.setConfirmPin('12345');
      expect(container.read(pinSetupProvider).isValid, isFalse);

      notifier.setCreatePin('123456');
      notifier.setConfirmPin('654321');
      expect(container.read(pinSetupProvider).isValid, isFalse);

      // Non-digit input is invalid
      notifier.setCreatePin('12345a');
      notifier.setConfirmPin('12345a');
      expect(container.read(pinSetupProvider).isValid, isFalse);

      notifier.setCreatePin('123456');
      notifier.setConfirmPin('123456');
      expect(container.read(pinSetupProvider).isValid, isTrue);
    });

    test('savePin saves to storage and returns true when valid', () async {
      final notifier = container.read(pinSetupProvider.notifier);
      notifier.setCreatePin('789123');
      notifier.setConfirmPin('789123');

      final success = await notifier.savePin();
      expect(success, isTrue);
      expect(container.read(pinSetupProvider).isSaving, isFalse);
      expect(container.read(pinSetupProvider).errorMessage, isNull);

      final service = container.read(pinStorageServiceProvider);
      expect(await service.hasEnrolledPin(), isTrue);

      final authState = container.read(appAuthStateProvider);
      expect(authState.hasEnrolledPin, isTrue);
    });

    test('savePin returns false when state is invalid', () async {
      final notifier = container.read(pinSetupProvider.notifier);
      notifier.setCreatePin('123');
      notifier.setConfirmPin('123');

      final success = await notifier.savePin();
      expect(success, isFalse);
    });
  });
}
