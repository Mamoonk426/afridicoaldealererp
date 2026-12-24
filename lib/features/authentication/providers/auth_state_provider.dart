import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'login_provider.dart';
import 'pin_setup_provider.dart';

/// State of user and device authentication.
enum AuthStatus {
  /// Initializing session state from storage
  initial,

  /// No active remote session, online login required
  unauthenticated,

  /// Valid remote session or unlocked terminal
  authenticated,

  /// Device enrolled with PIN but currently locked
  locked,

  /// Active password recovery flow; must set new password (CT-017)
  passwordRecovery,
}

@immutable
class AppAuthState {
  const AppAuthState({
    required this.status,
    this.user,
    this.session,
    this.hasEnrolledPin = false,
  });

  final AuthStatus status;
  final User? user;
  final Session? session;
  final bool hasEnrolledPin;

  bool get isAuthenticated => status == AuthStatus.authenticated;
  bool get isLocked => status == AuthStatus.locked;
  bool get isUnauthenticated => status == AuthStatus.unauthenticated;
  bool get isPasswordRecovery => status == AuthStatus.passwordRecovery;

  AppAuthState copyWith({
    AuthStatus? status,
    User? user,
    Session? session,
    bool? hasEnrolledPin,
    bool clearUser = false,
    bool clearSession = false,
  }) {
    return AppAuthState(
      status: status ?? this.status,
      user: clearUser ? null : (user ?? this.user),
      session: clearSession ? null : (session ?? this.session),
      hasEnrolledPin: hasEnrolledPin ?? this.hasEnrolledPin,
    );
  }
}

class AppAuthNotifier extends Notifier<AppAuthState> {
  StreamSubscription<AuthState>? _authSubscription;
  Future<void>? _initializeFuture;
  bool _disposed = false;

  @override
  AppAuthState build() {
    ref.onDispose(() {
      _disposed = true;
      _authSubscription?.cancel();
      _authSubscription = null;
    });
    unawaited(initialize());
    return const AppAuthState(status: AuthStatus.initial);
  }

  /// Initializes session and PIN state. Safe to call more than once; repeated
  /// calls share the same in-flight future and never attach a second listener.
  Future<void> initialize() => _initializeFuture ??= _initialize();

  Future<void> _initialize() async {
    if (_disposed) return;

    final pinService = ref.read(pinStorageServiceProvider);
    final hasPin = await pinService.hasEnrolledPin();
    if (_disposed) return;

    Session? session;
    User? user;
    try {
      final authService = ref.read(authenticationServiceProvider);
      session = authService.currentSession;
      user = authService.currentUser;

      // Subscribe exactly once to Supabase auth events.
      _authSubscription ??= authService.onAuthStateChange.listen(
        _handleAuthStateChange,
        onError: (Object _) {},
      );
    } catch (_) {
      // In offline or test environments without Supabase, proceed with local credentials
    }

    if (_disposed) return;

    if (hasPin) {
      state = AppAuthState(
        status: AuthStatus.locked,
        user: user,
        session: session,
        hasEnrolledPin: true,
      );
    } else if (session != null && !session.isExpired) {
      state = AppAuthState(
        status: AuthStatus.authenticated,
        user: user,
        session: session,
        hasEnrolledPin: false,
      );
    } else {
      state = AppAuthState(
        status: AuthStatus.unauthenticated,
        user: null,
        session: null,
        hasEnrolledPin: false,
      );
    }
  }

  /// Applies remote Supabase auth events without ever bypassing a locked
  /// terminal. Only a fresh login (initial/unauthenticated) may promote the
  /// app to authenticated based on a remote event.
  Future<void> _handleAuthStateChange(AuthState authState) async {
    if (_disposed) return;

    final event = authState.event;
    final newSession = authState.session;
    final newUser = newSession?.user;

    if (event == AuthChangeEvent.passwordRecovery) {
      state = state.copyWith(
        status: AuthStatus.passwordRecovery,
        user: newUser,
        session: newSession,
      );
      return;
    }

    // Only an explicit sign-out should revoke the locally unlocked terminal.
    // Supabase can emit INITIAL_SESSION with a null session during startup or
    // restoration. Treating every null-session event as sign-out can race a
    // successful local PIN unlock and immediately put the terminal back on
    // the PIN screen.
    if (event == AuthChangeEvent.signedOut) {
      final enrolled = await _readHasEnrolledPinFromStorage();
      if (_disposed) return;
      state = state.copyWith(
        status: enrolled ? AuthStatus.locked : AuthStatus.unauthenticated,
        hasEnrolledPin: enrolled,
        clearUser: true,
        clearSession: true,
      );
      return;
    }

    // A null INITIAL_SESSION (or another non-sign-out event) is not evidence
    // that the user signed out. Keep the current local lock/unlock decision.
    if (newSession == null) return;

    if (event == AuthChangeEvent.signedIn ||
        event == AuthChangeEvent.tokenRefreshed ||
        event == AuthChangeEvent.initialSession) {
      final canPromote =
          state.status == AuthStatus.initial ||
          state.status == AuthStatus.unauthenticated;
      state = state.copyWith(
        status: canPromote ? AuthStatus.authenticated : state.status,
        user: newUser,
        session: newSession,
      );
    }
  }

  /// Reads enrollment from secure storage so the startup window cannot pick
  /// the wrong route based on the in-memory default of `false`.
  Future<bool> _readHasEnrolledPinFromStorage() async {
    try {
      return await ref.read(pinStorageServiceProvider).hasEnrolledPin();
    } catch (_) {
      return state.hasEnrolledPin;
    }
  }

  void markUnlocked() {
    state = state.copyWith(status: AuthStatus.authenticated);
  }

  void setPasswordRecovery({User? user, Session? session}) {
    state = state.copyWith(
      status: AuthStatus.passwordRecovery,
      user: user,
      session: session,
    );
  }

  void lockTerminal() {
    state = state.copyWith(status: AuthStatus.locked);
  }

  void setPinEnrolled({required bool enrolled}) {
    state = state.copyWith(hasEnrolledPin: enrolled);
  }

  Future<void> signOut() async {
    await ref.read(authenticationServiceProvider).signOut();
    state = state.copyWith(
      status: state.hasEnrolledPin
          ? AuthStatus.locked
          : AuthStatus.unauthenticated,
      clearUser: true,
      clearSession: true,
    );
  }
}

/// Provider managing top-level authentication state and route protection.
final appAuthStateProvider = NotifierProvider<AppAuthNotifier, AppAuthState>(
  AppAuthNotifier.new,
);

/// Provider exposing whether current user can access protected application routes.
final canAccessProtectedRoutesProvider = Provider<bool>((ref) {
  final authState = ref.watch(appAuthStateProvider);
  return authState.isAuthenticated;
});
