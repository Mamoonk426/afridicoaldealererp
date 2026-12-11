import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/shell/app_shell.dart';
import '../../../app/theme/app_theme.dart';
import '../providers/auth_state_provider.dart';
import 'create_new_password_screen.dart';
import 'login_screen.dart';
import 'pin_unlock_screen.dart';

/// Top-level authentication gate widget that routes between:
/// - Initial loading state while restoring credentials.
/// - [LoginScreen] when unauthenticated and no local PIN is enrolled.
/// - [PinUnlockScreen] when terminal has an enrolled PIN and is locked.
/// - [AppShell] when authenticated and unlocked.
/// - [CreateNewPasswordScreen] when responding to a password recovery email.
class AuthGate extends ConsumerWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Whenever the terminal locks, dismiss anything stacked above the gate
    // (dialogs, bottom sheets, pushed screens) so the PIN screen cannot be
    // bypassed by an already-open overlay.
    ref.listen<AppAuthState>(appAuthStateProvider, (previous, next) {
      if (next.status != AuthStatus.locked) return;
      Navigator.of(
        context,
        rootNavigator: true,
      ).popUntil((route) => route.isFirst);
    });

    final authState = ref.watch(appAuthStateProvider);

    return switch (authState.status) {
      AuthStatus.initial => const Scaffold(
        backgroundColor: ErpColors.canvas,
        body: Center(child: CircularProgressIndicator(color: ErpColors.amber)),
      ),
      AuthStatus.unauthenticated => const LoginScreen(),
      AuthStatus.locked => const PinUnlockScreen(),
      AuthStatus.authenticated => const AppShell(),
      AuthStatus.passwordRecovery => const CreateNewPasswordScreen(),
    };
  }
}
