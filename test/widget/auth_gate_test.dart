import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/app/shell/app_shell.dart';
import 'package:afridicoaldealererp/app/theme/app_theme.dart';
import 'package:afridicoaldealererp/features/authentication/providers/auth_state_provider.dart';
import 'package:afridicoaldealererp/features/authentication/ui/auth_gate.dart';
import 'package:afridicoaldealererp/features/authentication/ui/create_new_password_screen.dart';
import 'package:afridicoaldealererp/features/authentication/ui/login_screen.dart';
import 'package:afridicoaldealererp/features/authentication/ui/pin_unlock_screen.dart';
import 'package:afridicoaldealererp/core/sync/providers/fresh_install_recovery_provider.dart';
import 'package:afridicoaldealererp/core/sync/services/fresh_install_recovery_service.dart';

class TestAuthNotifier extends AppAuthNotifier {
  TestAuthNotifier(this._initialState);
  final AppAuthState _initialState;

  @override
  AppAuthState build() => _initialState;
}

void main() {
  Widget buildTestApp(AppAuthState state) {
    return ProviderScope(
      overrides: [
        appAuthStateProvider.overrideWith(() => TestAuthNotifier(state)),
        freshInstallRecoveryProvider.overrideWith(
          (ref) async => const FreshInstallRecoveryResult(
            RecoveryDisposition.existingLocalData,
            0,
          ),
        ),
      ],
      child: MaterialApp(theme: AppTheme.light, home: const AuthGate()),
    );
  }

  group('AuthGate Widget Routing (CT-013)', () {
    testWidgets('renders loading spinner when auth status is initial', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        buildTestApp(const AppAuthState(status: AuthStatus.initial)),
      );

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.byType(LoginScreen), findsNothing);
      expect(find.byType(PinUnlockScreen), findsNothing);
      expect(find.byType(AppShell), findsNothing);
    });

    testWidgets('renders LoginScreen when auth status is unauthenticated', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        buildTestApp(const AppAuthState(status: AuthStatus.unauthenticated)),
      );
      await tester.pumpAndSettle();

      expect(find.byType(LoginScreen), findsOneWidget);
      expect(find.text('Sign In'), findsOneWidget);
      expect(find.text('Welcome Back'), findsOneWidget);
      expect(find.byType(AppShell), findsNothing);
      expect(find.byType(PinUnlockScreen), findsNothing);
    });

    testWidgets('renders PinUnlockScreen when auth status is locked', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        buildTestApp(
          const AppAuthState(status: AuthStatus.locked, hasEnrolledPin: true),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(PinUnlockScreen), findsOneWidget);
      expect(
        find.text('Enter your 6-digit PIN to unlock the application.'),
        findsOneWidget,
      );
      expect(find.text('Sign In with Password'), findsOneWidget);
      expect(find.byType(LoginScreen), findsNothing);
      expect(find.byType(AppShell), findsNothing);
    });

    testWidgets('renders AppShell when auth status is authenticated', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        buildTestApp(const AppAuthState(status: AuthStatus.authenticated)),
      );
      await tester.pumpAndSettle();

      expect(find.byType(AppShell), findsOneWidget);
      expect(find.text('Dealer'), findsOneWidget);
      expect(find.byType(LoginScreen), findsNothing);
      expect(find.byType(PinUnlockScreen), findsNothing);
    });

    testWidgets(
      'renders CreateNewPasswordScreen when auth status is passwordRecovery (CT-017)',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(
          buildTestApp(const AppAuthState(status: AuthStatus.passwordRecovery)),
        );
        await tester.pumpAndSettle();

        expect(find.byType(CreateNewPasswordScreen), findsOneWidget);
        expect(find.text('Create New Password'), findsOneWidget);
        expect(find.text('Update Password'), findsOneWidget);
        expect(find.byType(LoginScreen), findsNothing);
        expect(find.byType(AppShell), findsNothing);
      },
    );
  });
}
