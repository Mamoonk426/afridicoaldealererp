import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:afridicoaldealererp/features/authentication/providers/check_email_provider.dart';
import 'package:afridicoaldealererp/features/authentication/providers/forgot_password_provider.dart';
import 'package:afridicoaldealererp/features/authentication/providers/login_provider.dart';
import 'package:afridicoaldealererp/features/authentication/providers/new_password_provider.dart';
import 'package:afridicoaldealererp/features/authentication/services/authentication_service.dart';

class MockAuthServiceForPasswordReset implements AuthenticationService {
  MockAuthServiceForPasswordReset({
    this.shouldThrowOnReset = false,
    this.shouldThrowOnUpdate = false,
  });

  final bool shouldThrowOnReset;
  final bool shouldThrowOnUpdate;

  String? lastResetEmail;
  String? lastUpdatedPassword;

  @override
  Future<void> sendPasswordResetEmail({
    required String email,
    String? redirectTo,
  }) async {
    if (shouldThrowOnReset) {
      throw const AuthException('User not found or rate limit exceeded');
    }
    lastResetEmail = email;
  }

  @override
  Future<AuthSessionUrlResponse> exchangeRecoveryCode(
    String codeOrUrl, {
    String? email,
  }) async {
    if (shouldThrowOnReset) {
      throw const AuthException('Invalid or expired recovery code');
    }
    const testUser = User(
      id: 'mock-user-id',
      appMetadata: {},
      userMetadata: {},
      aud: 'authenticated',
      createdAt: '2026-01-01',
    );
    return AuthSessionUrlResponse(
      session: Session(
        accessToken: 'mock-access',
        tokenType: 'bearer',
        user: testUser,
      ),
      redirectType: 'recovery',
    );
  }

  @override
  Future<User> updatePassword({required String newPassword}) async {
    if (shouldThrowOnUpdate) {
      throw const AuthException(
        'Password must be different or session expired',
      );
    }
    lastUpdatedPassword = newPassword;
    return const User(
      id: 'mock-user-id',
      appMetadata: {},
      userMetadata: {},
      aud: 'authenticated',
      createdAt: '2026-01-01',
    );
  }

  @override
  Future<User> verifyRecoveryOtpAndUpdatePassword({
    required String email,
    required String token,
    required String newPassword,
  }) async {
    if (shouldThrowOnReset) {
      throw const AuthException('Invalid or expired 6-digit recovery code.');
    }
    return updatePassword(newPassword: newPassword);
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
  Future<User> signIn({
    required String email,
    required String password,
  }) async => throw UnimplementedError();
  @override
  Future<void> signOut() async {}
  @override
  Future<Session?> refreshSession() async => null;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ForgotPasswordNotifier (CT-017)', () {
    late ProviderContainer container;
    late MockAuthServiceForPasswordReset mockAuth;

    setUp(() {
      mockAuth = MockAuthServiceForPasswordReset();
      container = ProviderContainer(
        overrides: [authenticationServiceProvider.overrideWithValue(mockAuth)],
      );
    });

    tearDown(() => container.dispose());

    test('validates email format before submitting', () async {
      final notifier = container.read(forgotPasswordProvider.notifier);
      notifier.setEmail('invalid-email');

      expect(container.read(forgotPasswordProvider).isValid, isFalse);
      final result = await notifier.submit();
      expect(result, isFalse);
      expect(mockAuth.lastResetEmail, isNull);
    });

    test('calls sendPasswordResetEmail with valid email on submit', () async {
      final notifier = container.read(forgotPasswordProvider.notifier);
      notifier.setEmail('owner@afridicoal.com');

      expect(container.read(forgotPasswordProvider).isValid, isTrue);
      final result = await notifier.submit();
      expect(result, isTrue);
      expect(mockAuth.lastResetEmail, equals('owner@afridicoal.com'));
      expect(container.read(forgotPasswordProvider).isSuccess, isTrue);
      expect(container.read(forgotPasswordProvider).errorMessage, isNull);
    });

    test('captures AuthException and sets errorMessage', () async {
      final errorContainer = ProviderContainer(
        overrides: [
          authenticationServiceProvider.overrideWithValue(
            MockAuthServiceForPasswordReset(shouldThrowOnReset: true),
          ),
        ],
      );
      addTearDown(errorContainer.dispose);

      final notifier = errorContainer.read(forgotPasswordProvider.notifier);
      notifier.setEmail('unknown@afridicoal.com');

      final result = await notifier.submit();
      expect(result, isFalse);
      expect(errorContainer.read(forgotPasswordProvider).isSuccess, isFalse);
      expect(
        errorContainer.read(forgotPasswordProvider).errorMessage,
        contains('User not found'),
      );
    });
  });

  group('CheckEmailNotifier (CT-017)', () {
    late ProviderContainer container;
    late MockAuthServiceForPasswordReset mockAuth;

    setUp(() {
      mockAuth = MockAuthServiceForPasswordReset();
      container = ProviderContainer(
        overrides: [authenticationServiceProvider.overrideWithValue(mockAuth)],
      );
    });

    tearDown(() => container.dispose());

    test('rejects empty recovery code', () async {
      final notifier = container.read(checkEmailProvider.notifier);
      final ok = await notifier.verifyRecoveryCode('   ');
      expect(ok, isFalse);
      expect(
        container.read(checkEmailProvider).errorMessage,
        contains('Please enter'),
      );
    });

    test('exchanges recovery code or URL successfully', () async {
      final notifier = container.read(checkEmailProvider.notifier);
      final ok = await notifier.verifyRecoveryCode(
        'http://localhost:3000/?code=69adf744-d149-4213-8d66-13e14534e85a',
      );
      expect(ok, isTrue);
      expect(container.read(checkEmailProvider).errorMessage, isNull);
    });
  });

  group('NewPasswordNotifier (CT-017)', () {
    late ProviderContainer container;
    late MockAuthServiceForPasswordReset mockAuth;

    setUp(() {
      mockAuth = MockAuthServiceForPasswordReset();
      container = ProviderContainer(
        overrides: [authenticationServiceProvider.overrideWithValue(mockAuth)],
      );
    });

    tearDown(() => container.dispose());

    test(
      'validates minimum 8 characters and password confirmation match',
      () async {
        final notifier = container.read(newPasswordProvider.notifier);

        // Too short
        notifier.setPassword('short');
        notifier.setConfirmPassword('short');
        expect(container.read(newPasswordProvider).isValid, isFalse);

        // Mismatch
        notifier.setPassword('ValidPass123!');
        notifier.setConfirmPassword('Different123!');
        expect(container.read(newPasswordProvider).isValid, isFalse);

        // Valid match
        notifier.setConfirmPassword('ValidPass123!');
        expect(container.read(newPasswordProvider).isValid, isTrue);
      },
    );

    test('calls updatePassword on successful submit', () async {
      final notifier = container.read(newPasswordProvider.notifier);
      notifier.setPassword('SecretPassword123!');
      notifier.setConfirmPassword('SecretPassword123!');

      final result = await notifier.submit();
      expect(result, isTrue);
      expect(mockAuth.lastUpdatedPassword, equals('SecretPassword123!'));
      expect(container.read(newPasswordProvider).isSuccess, isTrue);
    });

    test('captures error on updatePassword failure', () async {
      final errorContainer = ProviderContainer(
        overrides: [
          authenticationServiceProvider.overrideWithValue(
            MockAuthServiceForPasswordReset(shouldThrowOnUpdate: true),
          ),
        ],
      );
      addTearDown(errorContainer.dispose);

      final notifier = errorContainer.read(newPasswordProvider.notifier);
      notifier.setPassword('NewPassword123!');
      notifier.setConfirmPassword('NewPassword123!');

      final result = await notifier.submit();
      expect(result, isFalse);
      expect(errorContainer.read(newPasswordProvider).isSuccess, isFalse);
      expect(
        errorContainer.read(newPasswordProvider).errorMessage,
        contains('Password must be different'),
      );
    });
  });
}
