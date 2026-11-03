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
  @override
  AppAuthState build() {
    initialize();
    return const AppAuthState(status: AuthStatus.initial);
  }

  Future<void> initialize() async {
    final pinService = ref.read(pinStorageServiceProvider);
    final hasPin = await pinService.hasEnrolledPin();

    Session? session;
    User? user;
    try {
      final authService = ref.read(authenticationServiceProvider);
      session = authService.currentSession;
      user = authService.currentUser;

      // Listen to Supabase auth events
      authService.onAuthStateChange.listen((authState) {
        final newSession = authState.session;
        final newUser = newSession?.user;

        if (authState.event == AuthChangeEvent.passwordRecovery) {
          state = state.copyWith(
            status: AuthStatus.passwordRecovery,
            user: newUser,
            session: newSession,
          );
        } else if (authState.event == AuthChangeEvent.signedOut ||
            newSession == null) {
          state = state.copyWith(
            status: state.hasEnrolledPin
                ? AuthStatus.locked
                : AuthStatus.unauthenticated,
            clearUser: true,
            clearSession: true,
          );
        } else if (authState.event == AuthChangeEvent.signedIn ||
            authState.event == AuthChangeEvent.tokenRefreshed) {
          state = state.copyWith(
            status: AuthStatus.authenticated,
            user: newUser,
            session: newSession,
          );
        }
      });
    } catch (_) {
      // In offline or test environments without Supabase, proceed with local credentials
    }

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
