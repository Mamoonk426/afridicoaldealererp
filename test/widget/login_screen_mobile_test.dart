import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'package:afridicoaldealererp/core/security/pin_storage_service.dart';
import 'package:afridicoaldealererp/features/authentication/providers/pin_setup_provider.dart';
import 'package:afridicoaldealererp/features/authentication/ui/login_screen.dart';

void main() {
  group('LoginScreen Mobile Layout & Interactions', () {
    testWidgets(
      'renders sleek mobile layout on standard phone viewport (390x844)',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        final pinService = PinStorageService(
          storage: const FlutterSecureStorage(),
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              pinStorageServiceProvider.overrideWithValue(pinService),
            ],
            child: const MaterialApp(home: LoginScreen()),
          ),
        );
        await tester.pumpAndSettle();

        // Mobile brand header is visible
        expect(find.textContaining('Coal Trading'), findsOneWidget);
        expect(find.textContaining('ERP'), findsWidgets);
        expect(find.text('BUSINESS MANAGEMENT SYSTEM'), findsOneWidget);

        // Card header
        expect(find.text('Welcome Back'), findsOneWidget);
        expect(
          find.text('Sign in to access your business workspace.'),
          findsOneWidget,
        );

        // Form fields
        expect(find.text('Email Address'), findsOneWidget);
        expect(find.text('Password'), findsOneWidget);
        expect(find.byType(TextFormField), findsNWidgets(2));

        // Actions
        expect(find.text('Remember this device'), findsOneWidget);
        expect(find.text('Forgot Password?'), findsOneWidget);
        expect(find.text('Sign In'), findsOneWidget);

        // Security footer & status
        expect(
          find.text('Secure access to your business records'),
          findsOneWidget,
        );
        expect(find.text('Offline-First Protected · v1.0.0'), findsOneWidget);
      },
    );

    testWidgets(
      'mobile layout adapts smoothly to compact phone viewport (360x740) without overflow',
      (tester) async {
        tester.view.physicalSize = const Size(360, 740);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          const ProviderScope(child: MaterialApp(home: LoginScreen())),
        );
        await tester.pumpAndSettle();

        expect(find.text('Welcome Back'), findsOneWidget);
        expect(find.text('Sign In'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('toggles password obscuring on mobile', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        const ProviderScope(child: MaterialApp(home: LoginScreen())),
      );
      await tester.pumpAndSettle();

      // Password field initially obscured
      final passwordField = tester.widget<TextField>(
        find.byType(TextField).last,
      );
      expect(passwordField.obscureText, isTrue);

      // Tap visibility toggle icon
      await tester.tap(find.byIcon(LucideIcons.eye));
      await tester.pumpAndSettle();

      final updatedField = tester.widget<TextField>(
        find.byType(TextField).last,
      );
      expect(updatedField.obscureText, isFalse);
    });

    testWidgets('tapping Remember this device row toggles checkbox state', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        const ProviderScope(child: MaterialApp(home: LoginScreen())),
      );
      await tester.pumpAndSettle();

      final checkboxBefore = tester.widget<Checkbox>(find.byType(Checkbox));
      expect(checkboxBefore.value, isTrue);

      // Tap on the text label
      await tester.tap(find.text('Remember this device'));
      await tester.pumpAndSettle();

      final checkboxAfter = tester.widget<Checkbox>(find.byType(Checkbox));
      expect(checkboxAfter.value, isFalse);
    });

    testWidgets('renders Unlock with PIN button on mobile when enrolled', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [pinEnrollmentProvider.overrideWith((ref) async => true)],
          child: const MaterialApp(home: LoginScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Unlock with PIN'), findsOneWidget);
      expect(find.byIcon(LucideIcons.keyRound), findsOneWidget);
    });
  });
}
