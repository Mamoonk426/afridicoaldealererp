import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'package:afridicoaldealererp/core/security/pin_storage_service.dart';
import 'package:afridicoaldealererp/features/authentication/ui/login_screen.dart';
import 'package:afridicoaldealererp/features/authentication/providers/pin_setup_provider.dart';
import 'package:afridicoaldealererp/features/authentication/ui/pin_setup_screen.dart';
import 'package:afridicoaldealererp/features/authentication/ui/pin_unlock_screen.dart';
import 'package:afridicoaldealererp/features/authentication/ui/forgot_password_screen.dart';
import 'package:afridicoaldealererp/features/authentication/ui/check_email_screen.dart';
import 'package:afridicoaldealererp/features/authentication/ui/create_new_password_screen.dart';

void main() {
  testWidgets('first Stitch screen renders the desktop login UI', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final pinService = PinStorageService(storage: const FlutterSecureStorage());
    await tester.pumpWidget(
      ProviderScope(
        overrides: [pinStorageServiceProvider.overrideWithValue(pinService)],
        child: const MaterialApp(home: LoginScreen()),
      ),
    );

    expect(find.text('Welcome Back'), findsOneWidget);
    expect(
      find.text('Sign in to access your business workspace.'),
      findsOneWidget,
    );
    expect(
      find.textContaining('Every Trade. Every Transaction.'),
      findsOneWidget,
    );
    expect(find.text('Sign In'), findsOneWidget);
    expect(find.text('Unlock with PIN'), findsNothing);
    expect(find.byType(TextFormField), findsNWidgets(2));
  });

  testWidgets('login screen validates empty and malformed email inputs', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      const ProviderScope(child: MaterialApp(home: LoginScreen())),
    );

    // Tap submit on empty form
    await tester.tap(find.text('Sign In'));
    await tester.pumpAndSettle();

    // 2 occurrences of "Enter your email address": 1 in hint text and 1 in validation error text
    expect(find.text('Enter your email address'), findsNWidgets(2));
    expect(find.text('Enter your password'), findsNWidgets(2));

    // Enter invalid email format
    final emailField = find.byType(TextFormField).first;
    await tester.enterText(emailField, 'not-an-email');
    await tester.tap(find.text('Sign In'));
    await tester.pumpAndSettle();

    expect(find.text('Enter a valid email address'), findsOneWidget);

    // Enter valid email format
    await tester.enterText(emailField, 'dealer@example.com');
    await tester.tap(find.text('Sign In'));
    await tester.pumpAndSettle();

    expect(find.text('Enter a valid email address'), findsNothing);
  });

  testWidgets('second Stitch screen renders local PIN setup', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      const ProviderScope(child: MaterialApp(home: PinSetupScreen())),
    );

    expect(find.text('Secure Your Device'), findsOneWidget);
    expect(
      find.text('Create a 6-digit PIN for quick access to your app.'),
      findsOneWidget,
    );
    expect(find.text('Create PIN'), findsOneWidget);
    expect(find.text('Confirm PIN'), findsOneWidget);
    expect(find.text('Save PIN'), findsOneWidget);
    expect(find.text('Back to Sign In'), findsOneWidget);
  });

  testWidgets('third Stitch screen renders PIN unlock keypad', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      const ProviderScope(child: MaterialApp(home: PinUnlockScreen())),
    );

    expect(find.text('Welcome Back'), findsOneWidget);
    expect(
      find.text('Enter your 6-digit PIN to unlock the application.'),
      findsOneWidget,
    );
    expect(find.text('Unlock'), findsOneWidget);
    expect(find.text('Sign In with Password'), findsOneWidget);
    expect(find.text('1'), findsOneWidget);
    expect(find.text('0'), findsOneWidget);
  });

  testWidgets('fourth Stitch screen renders password recovery form', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      const ProviderScope(child: MaterialApp(home: ForgotPasswordScreen())),
    );

    expect(find.text('Forgot Your Password?'), findsOneWidget);
    expect(find.text('Send Reset Link'), findsOneWidget);
    expect(find.text('Back to Sign In'), findsOneWidget);
    expect(find.byType(TextFormField), findsOneWidget);
  });

  testWidgets('fifth Stitch screen renders email confirmation', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      const ProviderScope(child: MaterialApp(home: CheckEmailScreen())),
    );

    expect(find.text('Check Your Email'), findsOneWidget);
    expect(find.textContaining('If an account exists'), findsOneWidget);
    expect(find.text('Back to Sign In'), findsOneWidget);
    expect(find.text('Resend Link'), findsOneWidget);
  });

  testWidgets('sixth Stitch screen renders new password form', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      const ProviderScope(child: MaterialApp(home: CreateNewPasswordScreen())),
    );

    expect(find.text('Create New Password'), findsOneWidget);
    expect(find.text('Update Password'), findsOneWidget);
    expect(find.text('Back to Sign In'), findsOneWidget);
    expect(find.byType(TextFormField), findsNWidgets(2));
  });
}
