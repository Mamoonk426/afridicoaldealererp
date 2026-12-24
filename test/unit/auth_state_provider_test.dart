import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:afridicoaldealererp/core/security/pin_storage_service.dart';
import 'package:afridicoaldealererp/features/authentication/providers/auth_state_provider.dart';
import 'package:afridicoaldealererp/features/authentication/providers/login_provider.dart';
import 'package:afridicoaldealererp/features/authentication/providers/pin_setup_provider.dart';
import 'package:afridicoaldealererp/features/authentication/services/authentication_service.dart';
import 'package:afridicoaldealererp/features/authentication/services/session_inactivity_service.dart';

class FakeAuthenticationService implements AuthenticationService {
  FakeAuthenticationService({this.session, this.user});

  Session? session;
  User? user;
  final StreamController<AuthState> _controller =
      StreamController<AuthState>.broadcast();

  bool didCallSignOut = false;
  int subscriptionCount = 0;

  @override
  Stream<AuthState> get onAuthStateChange {
    subscriptionCount++;
    return _controller.stream;
  }

  @override
  User? get currentUser => user;

  @override
  Session? get currentSession => session;

  @override
  bool get isAuthenticated => session != null && !session!.isExpired;

  @override
  Future<User> signIn({required String email, required String password}) async {
    return user!;
  }

  @override
  Future<void> signOut() async {
    didCallSignOut = true;
    session = null;
    user = null;
    _controller.add(const AuthState(AuthChangeEvent.signedOut, null));
  }

  @override
  Future<Session?> refreshSession() async {
    return session;
  }

  @override
  Future<void> sendPasswordResetEmail({
    required String email,
    String? redirectTo,
  }) async {}

  @override
  Future<AuthSessionUrlResponse> exchangeRecoveryCode(
    String codeOrUrl, {
    String? email,
  }) async {
    const dummyUser = User(
      id: 'mock-user-id',
      appMetadata: {},
      userMetadata: {},
      aud: 'authenticated',
      createdAt: '2026-01-01',
    );
    final validSession =
        session ??
        Session(
          accessToken: 'mock-token',
          tokenType: 'bearer',
          user: dummyUser,
        );
    return AuthSessionUrlResponse(
      session: validSession,
      redirectType: 'recovery',
    );
  }

  @override
  Future<User> updatePassword({required String newPassword}) async {
    return user!;
  }

  @override
  Future<User> verifyRecoveryOtpAndUpdatePassword({
    required String email,
    required String token,
    required String newPassword,
  }) async {
    return user!;
  }

  void emitAuthChange(AuthChangeEvent event, Session? session) {
    this.session = session;
    user = session?.user;
    _controller.add(AuthState(event, session));
  }
}

class FakePinStorageService extends PinStorageService {
  FakePinStorageService({this.enrolled = false});
  bool enrolled;

  @override
  Future<bool> hasEnrolledPin() async => enrolled;
}

User _createTestUser() {
  return User(
    id: 'user-dealer-1234',
    appMetadata: {},
    userMetadata: {},
    aud: 'authenticated',
    createdAt: DateTime.now().toIso8601String(),
  );
}

Session _createTestSession({required User user, bool expired = false}) {
  return Session(
    accessToken: 'test-access-token',
    tokenType: 'bearer',
    user: user,
    expiresIn: expired ? -100 : 3600,
  );
}

void main() {
  group('AppAuthNotifier & canAccessProtectedRoutesProvider (CT-013)', () {
    test('initializes to locked when device has enrolled PIN', () async {
      final fakePin = FakePinStorageService(enrolled: true);
      final fakeAuth = FakeAuthenticationService();

      final container = ProviderContainer(
        overrides: [
          pinStorageServiceProvider.overrideWithValue(fakePin),
          authenticationServiceProvider.overrideWithValue(fakeAuth),
        ],
      );
      addTearDown(container.dispose);

      // Read initial state
      final notifier = container.read(appAuthStateProvider.notifier);
      expect(
        container.read(appAuthStateProvider).status,
        equals(AuthStatus.initial),
      );

      await notifier.initialize();

      final resolvedState = container.read(appAuthStateProvider);
      expect(resolvedState.status, equals(AuthStatus.locked));
      expect(resolvedState.hasEnrolledPin, isTrue);
      expect(resolvedState.isLocked, isTrue);
      expect(container.read(canAccessProtectedRoutesProvider), isFalse);
    });

    test(
      'initializes to authenticated when valid session exists and no PIN',
      () async {
        final fakePin = FakePinStorageService(enrolled: false);
        final testUser = _createTestUser();
        final testSession = _createTestSession(user: testUser);
        final fakeAuth = FakeAuthenticationService(
          user: testUser,
          session: testSession,
        );

        final container = ProviderContainer(
          overrides: [
            pinStorageServiceProvider.overrideWithValue(fakePin),
            authenticationServiceProvider.overrideWithValue(fakeAuth),
          ],
        );
        addTearDown(container.dispose);

        final notifier = container.read(appAuthStateProvider.notifier);
        await notifier.initialize();

        final state = container.read(appAuthStateProvider);
        expect(state.status, equals(AuthStatus.authenticated));
        expect(state.hasEnrolledPin, isFalse);
        expect(state.isAuthenticated, isTrue);
        expect(state.user?.id, equals('user-dealer-1234'));
        expect(container.read(canAccessProtectedRoutesProvider), isTrue);
      },
    );

    test('initializes to unauthenticated when no session and no PIN', () async {
      final fakePin = FakePinStorageService(enrolled: false);
      final fakeAuth = FakeAuthenticationService(user: null, session: null);

      final container = ProviderContainer(
        overrides: [
          pinStorageServiceProvider.overrideWithValue(fakePin),
          authenticationServiceProvider.overrideWithValue(fakeAuth),
        ],
      );
      addTearDown(container.dispose);

      final notifier = container.read(appAuthStateProvider.notifier);
      await notifier.initialize();

      final state = container.read(appAuthStateProvider);
      expect(state.status, equals(AuthStatus.unauthenticated));
      expect(state.isUnauthenticated, isTrue);
      expect(container.read(canAccessProtectedRoutesProvider), isFalse);
    });

    test(
      'remote signedIn auth event promotes state to authenticated',
      () async {
        final fakePin = FakePinStorageService(enrolled: false);
        final fakeAuth = FakeAuthenticationService();

        final container = ProviderContainer(
          overrides: [
            pinStorageServiceProvider.overrideWithValue(fakePin),
            authenticationServiceProvider.overrideWithValue(fakeAuth),
          ],
        );
        addTearDown(container.dispose);

        final notifier = container.read(appAuthStateProvider.notifier);
        await notifier.initialize();
        expect(
          container.read(appAuthStateProvider).status,
          equals(AuthStatus.unauthenticated),
        );

        // Emit signedIn event
        final user = _createTestUser();
        final session = _createTestSession(user: user);
        fakeAuth.emitAuthChange(AuthChangeEvent.signedIn, session);

        await Future<void>.delayed(const Duration(milliseconds: 10));

        final state = container.read(appAuthStateProvider);
        expect(state.status, equals(AuthStatus.authenticated));
        expect(state.isAuthenticated, isTrue);
        expect(state.user?.id, equals('user-dealer-1234'));
        expect(container.read(canAccessProtectedRoutesProvider), isTrue);
      },
    );

    test('tokenRefreshed cannot unlock a locked terminal', () async {
      final fakePin = FakePinStorageService(enrolled: true);
      final fakeAuth = FakeAuthenticationService();

      final container = ProviderContainer(
        overrides: [
          pinStorageServiceProvider.overrideWithValue(fakePin),
          authenticationServiceProvider.overrideWithValue(fakeAuth),
        ],
      );
      addTearDown(container.dispose);

      final notifier = container.read(appAuthStateProvider.notifier);
      await notifier.initialize();
      expect(container.read(appAuthStateProvider).isLocked, isTrue);

      final user = _createTestUser();
      final session = _createTestSession(user: user);
      fakeAuth.emitAuthChange(AuthChangeEvent.tokenRefreshed, session);
      await Future<void>.delayed(const Duration(milliseconds: 10));

      final state = container.read(appAuthStateProvider);
      expect(state.status, equals(AuthStatus.locked));
      expect(state.isLocked, isTrue);
      expect(state.session, isNotNull);
      expect(state.user?.id, equals('user-dealer-1234'));
    });

    test('signedIn cannot unlock a locked terminal', () async {
      final fakePin = FakePinStorageService(enrolled: true);
      final fakeAuth = FakeAuthenticationService();

      final container = ProviderContainer(
        overrides: [
          pinStorageServiceProvider.overrideWithValue(fakePin),
          authenticationServiceProvider.overrideWithValue(fakeAuth),
        ],
      );
      addTearDown(container.dispose);

      final notifier = container.read(appAuthStateProvider.notifier);
      await notifier.initialize();
      expect(container.read(appAuthStateProvider).isLocked, isTrue);

      final user = _createTestUser();
      final session = _createTestSession(user: user);
      fakeAuth.emitAuthChange(AuthChangeEvent.signedIn, session);
      await Future<void>.delayed(const Duration(milliseconds: 10));

      final state = container.read(appAuthStateProvider);
      expect(state.status, equals(AuthStatus.locked));
      expect(state.isLocked, isTrue);
      expect(state.session, isNotNull);
    });

    test('null INITIAL_SESSION after local unlock does not re-lock terminal', () async {
      final fakePin = FakePinStorageService(enrolled: true);
      final fakeAuth = FakeAuthenticationService();
      final container = ProviderContainer(
        overrides: [
          pinStorageServiceProvider.overrideWithValue(fakePin),
          authenticationServiceProvider.overrideWithValue(fakeAuth),
        ],
      );
      addTearDown(container.dispose);

      final notifier = container.read(appAuthStateProvider.notifier);
      await notifier.initialize();
      expect(container.read(appAuthStateProvider).isLocked, isTrue);

      notifier.markUnlocked();
      expect(container.read(appAuthStateProvider).isAuthenticated, isTrue);

      // Supabase may emit this during auth restoration after the local unlock.
      fakeAuth.emitAuthChange(AuthChangeEvent.initialSession, null);
      await Future<void>.delayed(const Duration(milliseconds: 10));

      expect(container.read(appAuthStateProvider).isAuthenticated, isTrue);
      expect(container.read(appAuthStateProvider).isLocked, isFalse);
    });

    test('signedOut consults stored enrollment for the locked route', () async {
      final fakePin = FakePinStorageService(enrolled: true);
      final fakeAuth = FakeAuthenticationService();

      final container = ProviderContainer(
        overrides: [
          pinStorageServiceProvider.overrideWithValue(fakePin),
          authenticationServiceProvider.overrideWithValue(fakeAuth),
        ],
      );
      addTearDown(container.dispose);

      final notifier = container.read(appAuthStateProvider.notifier);
      await notifier.initialize();

      fakeAuth.emitAuthChange(AuthChangeEvent.signedOut, null);
      await Future<void>.delayed(const Duration(milliseconds: 10));

      final state = container.read(appAuthStateProvider);
      expect(state.status, equals(AuthStatus.locked));
      expect(state.hasEnrolledPin, isTrue);
      expect(state.session, isNull);
    });

    test('duplicate initialize subscribes to auth events only once', () async {
      final fakePin = FakePinStorageService(enrolled: false);
      final fakeAuth = FakeAuthenticationService();

      final container = ProviderContainer(
        overrides: [
          pinStorageServiceProvider.overrideWithValue(fakePin),
          authenticationServiceProvider.overrideWithValue(fakeAuth),
        ],
      );
      addTearDown(container.dispose);

      final notifier = container.read(appAuthStateProvider.notifier);
      await notifier.initialize();
      await notifier.initialize();
      await notifier.initialize();

      expect(fakeAuth.subscriptionCount, equals(1));
    });

    test(
      'resuming after 10 minutes in background locks the terminal',
      () async {
        final fakePin = FakePinStorageService(enrolled: true);
        final fakeAuth = FakeAuthenticationService();

        final container = ProviderContainer(
          overrides: [
            pinStorageServiceProvider.overrideWithValue(fakePin),
            authenticationServiceProvider.overrideWithValue(fakeAuth),
          ],
        );
        addTearDown(container.dispose);

        final notifier = container.read(appAuthStateProvider.notifier);
        await notifier.initialize();
        notifier.markUnlocked();
        expect(container.read(appAuthStateProvider).isAuthenticated, isTrue);

        var clock = DateTime.utc(2026, 12, 4, 10, 0, 0);
        final service = SessionInactivityService(
          clock: () => clock,
          onTimeout: notifier.lockTerminal,
        );
        addTearDown(service.dispose);
        service.start();

        service.didChangeAppLifecycleState(AppLifecycleState.paused);
        clock = clock.add(const Duration(minutes: 10, seconds: 1));
        service.didChangeAppLifecycleState(AppLifecycleState.resumed);

        expect(container.read(appAuthStateProvider).isLocked, isTrue);
      },
    );

    test(
      'markUnlocked and lockTerminal toggle authentication status correctly',
      () async {
        final fakePin = FakePinStorageService(enrolled: true);
        final fakeAuth = FakeAuthenticationService();

        final container = ProviderContainer(
          overrides: [
            pinStorageServiceProvider.overrideWithValue(fakePin),
            authenticationServiceProvider.overrideWithValue(fakeAuth),
          ],
        );
        addTearDown(container.dispose);

        final notifier = container.read(appAuthStateProvider.notifier);
        await notifier.initialize();
        expect(
          container.read(appAuthStateProvider).status,
          equals(AuthStatus.locked),
        );

        // Unlock
        notifier.markUnlocked();
        expect(
          container.read(appAuthStateProvider).status,
          equals(AuthStatus.authenticated),
        );
        expect(container.read(canAccessProtectedRoutesProvider), isTrue);

        // Re-lock terminal
        notifier.lockTerminal();
        expect(
          container.read(appAuthStateProvider).status,
          equals(AuthStatus.locked),
        );
        expect(container.read(canAccessProtectedRoutesProvider), isFalse);
      },
    );

    test('signOut triggers authentication service and updates state', () async {
      final fakePin = FakePinStorageService(enrolled: false);
      final user = _createTestUser();
      final session = _createTestSession(user: user);
      final fakeAuth = FakeAuthenticationService(user: user, session: session);

      final container = ProviderContainer(
        overrides: [
          pinStorageServiceProvider.overrideWithValue(fakePin),
          authenticationServiceProvider.overrideWithValue(fakeAuth),
        ],
      );
      addTearDown(container.dispose);

      final notifier = container.read(appAuthStateProvider.notifier);
      await notifier.initialize();
      expect(
        container.read(appAuthStateProvider).status,
        equals(AuthStatus.authenticated),
      );

      await notifier.signOut();

      expect(fakeAuth.didCallSignOut, isTrue);
      final state = container.read(appAuthStateProvider);
      expect(state.status, equals(AuthStatus.unauthenticated));
      expect(state.user, isNull);
      expect(state.session, isNull);
      expect(container.read(canAccessProtectedRoutesProvider), isFalse);
    });

    test(
      'passwordRecovery event transitions state to AuthStatus.passwordRecovery',
      () async {
        final fakePin = FakePinStorageService(enrolled: false);
        final fakeAuth = FakeAuthenticationService();

        final container = ProviderContainer(
          overrides: [
            pinStorageServiceProvider.overrideWithValue(fakePin),
            authenticationServiceProvider.overrideWithValue(fakeAuth),
          ],
        );
        addTearDown(container.dispose);

        final notifier = container.read(appAuthStateProvider.notifier);
        await notifier.initialize();

        final user = _createTestUser();
        final session = _createTestSession(user: user);
        fakeAuth.emitAuthChange(AuthChangeEvent.passwordRecovery, session);

        await Future<void>.delayed(const Duration(milliseconds: 10));

        final state = container.read(appAuthStateProvider);
        expect(state.status, equals(AuthStatus.passwordRecovery));
        expect(state.isPasswordRecovery, isTrue);
        expect(state.user?.id, equals('user-dealer-1234'));
        expect(container.read(canAccessProtectedRoutesProvider), isFalse);
      },
    );
  });
}
