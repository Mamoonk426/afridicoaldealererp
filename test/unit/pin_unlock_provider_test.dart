import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:afridicoaldealererp/core/security/pin_storage_service.dart';
import 'package:afridicoaldealererp/features/authentication/providers/login_provider.dart';
import 'package:afridicoaldealererp/features/authentication/providers/pin_setup_provider.dart';
import 'package:afridicoaldealererp/features/authentication/providers/pin_unlock_provider.dart';
import 'package:afridicoaldealererp/features/authentication/services/authentication_service.dart';

class MockAuthServiceForRecovery implements AuthenticationService {
  MockAuthServiceForRecovery({this.shouldFail = false});
  final bool shouldFail;

  @override
  Future<User> signIn({required String email, required String password}) async {
    if (shouldFail) {
      throw const AuthException('Invalid login credentials');
    }
    return const User(
      id: 'mock-user-id',
      appMetadata: {},
      userMetadata: {},
      aud: 'authenticated',
      createdAt: '2026-01-01',
    );
  }

  @override
  Stream<AuthState> get onAuthStateChange => const Stream.empty();
  @override
  User? get currentUser => null;
  @override
  Session? get currentSession => null;
  @override
  bool get isAuthenticated => false;
  @override
  Future<void> signOut() async {}
  @override
  Future<Session?> refreshSession() async => null;
  @override
  Future<void> sendPasswordResetEmail({
    required String email,
    String? redirectTo,
  }) async {}
  @override
  Future<AuthSessionUrlResponse> exchangeRecoveryCode(
    String codeOrUrl, {
    String? email,
  }) async => AuthSessionUrlResponse(
    session: Session(
      accessToken: 'mock-access',
      tokenType: 'bearer',
      user: const User(
        id: 'mock-user-id',
        appMetadata: {},
        userMetadata: {},
        aud: 'authenticated',
        createdAt: '2026-01-01',
      ),
    ),
    redirectType: 'recovery',
  );
  @override
  Future<User> updatePassword({required String newPassword}) async =>
      const User(
        id: 'mock-user-id',
        appMetadata: {},
        userMetadata: {},
        aud: 'authenticated',
        createdAt: '2026-01-01',
      );
  @override
  Future<User> verifyRecoveryOtpAndUpdatePassword({
    required String email,
    required String token,
    required String newPassword,
  }) async => updatePassword(newPassword: newPassword);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('PinUnlockProvider', () {
    late ProviderContainer container;
    late PinStorageService pinService;
    final inMemoryStorage = <String, String>{};
    late MockAuthServiceForRecovery mockAuth;

    setUp(() async {
      inMemoryStorage.clear();
      FlutterSecureStorage.setMockInitialValues(inMemoryStorage);
      final mockStorage = const FlutterSecureStorage();
      pinService = PinStorageService(storage: mockStorage);
      mockAuth = MockAuthServiceForRecovery();

      // Enroll initial PIN
      await pinService.savePin('654321');

      container = ProviderContainer(
        overrides: [
          pinStorageServiceProvider.overrideWithValue(pinService),
          authenticationServiceProvider.overrideWithValue(mockAuth),
        ],
      );
    });

    tearDown(() {
      container.dispose();
    });

    test('verification storage exception is surfaced without counting as wrong PIN', () async {
      final throwingService = _ThrowingVerifyPinStorageService(
        storage: const FlutterSecureStorage(),
      );
      final errorContainer = ProviderContainer(
        overrides: [
          pinStorageServiceProvider.overrideWithValue(throwingService),
          authenticationServiceProvider.overrideWithValue(mockAuth),
        ],
      );
      addTearDown(errorContainer.dispose);

      final notifier = errorContainer.read(pinUnlockProvider.notifier);
      await Future<void>.delayed(Duration.zero);
      for (final digit in '654321'.split('')) {
        notifier.addDigit(digit);
      }

      final result = await notifier.verify();
      final state = errorContainer.read(pinUnlockProvider);

      expect(result, equals(PinVerificationResult.incorrect));
      expect(state.isVerifying, isFalse);
      expect(state.enteredPin, isEmpty);
      expect(state.failedAttempts, equals(0));
      expect(state.errorMessage, contains('secure storage is unavailable'));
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

    test(
      'storage exception shows an error without consuming a PIN attempt',
      () async {
        final throwingService = _ThrowingVerifyPinStorageService(
          storage: const FlutterSecureStorage(),
        );
        final errorContainer = ProviderContainer(
          overrides: [
            pinStorageServiceProvider.overrideWithValue(throwingService),
            authenticationServiceProvider.overrideWithValue(mockAuth),
          ],
        );
        addTearDown(errorContainer.dispose);

        final notifier = errorContainer.read(pinUnlockProvider.notifier);
        await Future<void>.delayed(Duration.zero);
        for (final digit in '654321'.split('')) {
          notifier.addDigit(digit);
        }

        final result = await notifier.verify();
        final state = errorContainer.read(pinUnlockProvider);
        expect(result, equals(PinVerificationResult.incorrect));
        expect(state.isVerifying, isFalse);
        expect(state.enteredPin, isEmpty);
        expect(state.errorMessage, contains('Unable to verify PIN'));
        expect(state.failedAttempts, equals(0));
      },
    );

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

    test(
      'recoverWithOnlineCredentials resets lockout and clears PIN on success',
      () async {
        final notifier = container.read(pinUnlockProvider.notifier);

        // Lockout by failing 5 times
        for (var i = 0; i < 5; i++) {
          for (final ch in '000000'.split('')) {
            notifier.addDigit(ch);
          }
          await notifier.verify();
        }
        expect(container.read(pinUnlockProvider).isLockedOut, isTrue);

        final recovered = await notifier.recoverWithOnlineCredentials(
          email: 'owner@afridicoal.com',
          password: 'correct-password',
        );

        expect(recovered, isTrue);
        expect(container.read(pinUnlockProvider).isLockedOut, isFalse);
        expect(container.read(pinUnlockProvider).failedAttempts, equals(0));
        expect(container.read(pinUnlockProvider).errorMessage, isNull);

        // Verify PIN was cleared in storage so user can enroll a fresh one
        expect(await pinService.hasEnrolledPin(), isFalse);
      },
    );

    test(
      'recoverWithOnlineCredentials sets error message on auth failure',
      () async {
        final failContainer = ProviderContainer(
          overrides: [
            pinStorageServiceProvider.overrideWithValue(pinService),
            authenticationServiceProvider.overrideWithValue(
              MockAuthServiceForRecovery(shouldFail: true),
            ),
          ],
        );
        addTearDown(failContainer.dispose);

        final notifier = failContainer.read(pinUnlockProvider.notifier);
        final recovered = await notifier.recoverWithOnlineCredentials(
          email: 'owner@afridicoal.com',
          password: 'wrong-password',
        );

        expect(recovered, isFalse);
        expect(
          failContainer.read(pinUnlockProvider).errorMessage,
          contains('Invalid login credentials'),
        );
      },
    );

    test('calling verify() twice quickly runs service once and second returns incorrect without changing failedAttempts', () async {
      final started = Completer<void>();
      final release = Completer<void>();
      final spyPinService = _BlockingVerifyPinStorageService(
        storage: const FlutterSecureStorage(),
        onVerifyStarted: () {
          if (!started.isCompleted) started.complete();
          return release.future;
        },
      );

      final raceContainer = ProviderContainer(
        overrides: [
          pinStorageServiceProvider.overrideWithValue(spyPinService),
          authenticationServiceProvider.overrideWithValue(mockAuth),
        ],
      );
      addTearDown(raceContainer.dispose);

      final notifier = raceContainer.read(pinUnlockProvider.notifier);
      // Let _initStatus complete
      await Future<void>.delayed(Duration.zero);

      for (final ch in '000000'.split('')) {
        notifier.addDigit(ch);
      }

      final firstCall = notifier.verify();
      await started.future;
      expect(raceContainer.read(pinUnlockProvider).isVerifying, isTrue);

      // Second rapid call while first is still verifying
      final secondResult = await notifier.verify();
      expect(secondResult, equals(PinVerificationResult.incorrect));
      expect(spyPinService.verifyCalls, equals(1));
      expect(raceContainer.read(pinUnlockProvider).failedAttempts, equals(0));
      expect(raceContainer.read(pinUnlockProvider).isVerifying, isTrue);

      release.complete();
      final firstResult = await firstCall;
      expect(firstResult, equals(PinVerificationResult.incorrect));
      expect(spyPinService.verifyCalls, equals(1));
      expect(raceContainer.read(pinUnlockProvider).failedAttempts, equals(1));
      expect(raceContainer.read(pinUnlockProvider).isVerifying, isFalse);
    });

    test('calling verify() twice quickly runs service once and second returns incorrect without changing failedAttempts', () async {
      final started = Completer<void>();
      final release = Completer<void>();
      final spyPinService = _BlockingVerifyPinStorageService(
        storage: const FlutterSecureStorage(),
        onVerifyStarted: () {
          if (!started.isCompleted) started.complete();
          return release.future;
        },
      );

      final raceContainer = ProviderContainer(
        overrides: [
          pinStorageServiceProvider.overrideWithValue(spyPinService),
          authenticationServiceProvider.overrideWithValue(mockAuth),
        ],
      );
      addTearDown(raceContainer.dispose);

      final notifier = raceContainer.read(pinUnlockProvider.notifier);
      // Let _initStatus complete
      await Future<void>.delayed(Duration.zero);

      for (final ch in '000000'.split('')) {
        notifier.addDigit(ch);
      }

      final firstCall = notifier.verify();
      await started.future;
      expect(raceContainer.read(pinUnlockProvider).isVerifying, isTrue);

      // Second rapid call while first is still verifying
      final secondResult = await notifier.verify();
      expect(secondResult, equals(PinVerificationResult.incorrect));
      expect(spyPinService.verifyCalls, equals(1));
      expect(raceContainer.read(pinUnlockProvider).failedAttempts, equals(0));
      expect(raceContainer.read(pinUnlockProvider).isVerifying, isTrue);

      release.complete();
      final firstResult = await firstCall;
      expect(firstResult, equals(PinVerificationResult.incorrect));
      expect(spyPinService.verifyCalls, equals(1));
      expect(raceContainer.read(pinUnlockProvider).failedAttempts, equals(1));
      expect(raceContainer.read(pinUnlockProvider).isVerifying, isFalse);
    });

    test('corrupt verifier sets needsRecovery without incrementing failedAttempts and recovery resets it', () async {
      final notifier = container.read(pinUnlockProvider.notifier);
      await Future<void>.delayed(Duration.zero);

      // One legitimate wrong attempt first so failedAttempts == 1
      for (final ch in '000000'.split('')) {
        notifier.addDigit(ch);
      }
      expect(await notifier.verify(), equals(PinVerificationResult.incorrect));
      expect(container.read(pinUnlockProvider).failedAttempts, equals(1));

      // Corrupt the stored verifier in storage
      inMemoryStorage['local_pin_hash'] = 'v2:pbkdf2_sha256:50000:badhex';

      for (final ch in '654321'.split('')) {
        notifier.addDigit(ch);
      }
      final result = await notifier.verify();
      expect(result, equals(PinVerificationResult.notEnrolled));

      final stateAfterCorrupt = container.read(pinUnlockProvider);
      expect(stateAfterCorrupt.needsRecovery, isTrue);
      expect(stateAfterCorrupt.isVerifying, isFalse);
      expect(stateAfterCorrupt.enteredPin, isEmpty);
      expect(stateAfterCorrupt.failedAttempts, equals(1));
      expect(
        stateAfterCorrupt.errorMessage,
        equals(
          'Saved PIN data could not be read. Please recover your PIN with your account password.',
        ),
      );
      expect(stateAfterCorrupt.errorMessage, isNot(contains('Incorrect PIN')));

      // Keypad input should be ignored while needsRecovery is true
      notifier.addDigit('1');
      expect(container.read(pinUnlockProvider).enteredPin, isEmpty);

      // Successful online credential recovery clears needsRecovery
      final recovered = await notifier.recoverWithOnlineCredentials(
        email: 'owner@afridicoal.com',
        password: 'correct-password',
      );
      expect(recovered, isTrue);
      final stateAfterRecovery = container.read(pinUnlockProvider);
      expect(stateAfterRecovery.needsRecovery, isFalse);
      expect(stateAfterRecovery.failedAttempts, equals(0));
      expect(stateAfterRecovery.errorMessage, isNull);
    });

    test('corrupt verifier sets needsRecovery without incrementing failedAttempts and recovery resets it', () async {
      final notifier = container.read(pinUnlockProvider.notifier);
      await Future<void>.delayed(Duration.zero);

      // One legitimate wrong attempt first so failedAttempts == 1
      for (final ch in '000000'.split('')) {
        notifier.addDigit(ch);
      }
      expect(await notifier.verify(), equals(PinVerificationResult.incorrect));
      expect(container.read(pinUnlockProvider).failedAttempts, equals(1));

      // Corrupt the stored verifier in storage
      inMemoryStorage['local_pin_hash'] = 'v2:pbkdf2_sha256:50000:badhex';

      for (final ch in '654321'.split('')) {
        notifier.addDigit(ch);
      }
      final result = await notifier.verify();
      expect(result, equals(PinVerificationResult.notEnrolled));

      final stateAfterCorrupt = container.read(pinUnlockProvider);
      expect(stateAfterCorrupt.needsRecovery, isTrue);
      expect(stateAfterCorrupt.isVerifying, isFalse);
      expect(stateAfterCorrupt.enteredPin, isEmpty);
      expect(stateAfterCorrupt.failedAttempts, equals(1));
      expect(
        stateAfterCorrupt.errorMessage,
        equals(
          'Saved PIN data could not be read. Please recover your PIN with your account password.',
        ),
      );
      expect(stateAfterCorrupt.errorMessage, isNot(contains('Incorrect PIN')));

      // Keypad input should be ignored while needsRecovery is true
      notifier.addDigit('1');
      expect(container.read(pinUnlockProvider).enteredPin, isEmpty);

      // Successful online credential recovery clears needsRecovery
      final recovered = await notifier.recoverWithOnlineCredentials(
        email: 'owner@afridicoal.com',
        password: 'correct-password',
      );
      expect(recovered, isTrue);
      final stateAfterRecovery = container.read(pinUnlockProvider);
      expect(stateAfterRecovery.needsRecovery, isFalse);
      expect(stateAfterRecovery.failedAttempts, equals(0));
      expect(stateAfterRecovery.errorMessage, isNull);
    });
  });
}

class _BlockingVerifyPinStorageService extends PinStorageService {
  _BlockingVerifyPinStorageService({
    super.storage,
    required this.onVerifyStarted,
  });

  final Future<void> Function() onVerifyStarted;
  int verifyCalls = 0;

  @override
  Future<PinVerificationResult> verifyPin(String enteredPin) async {
    verifyCalls++;
    await onVerifyStarted();
    return super.verifyPin(enteredPin);
  }
}

class _ThrowingVerifyPinStorageService extends PinStorageService {
  _ThrowingVerifyPinStorageService({super.storage});

  @override
  Future<PinVerificationResult> verifyPin(String enteredPin) async {
    throw StateError('native secure storage unavailable');
  }
}
