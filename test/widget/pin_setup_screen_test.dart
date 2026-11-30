import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/app/theme/app_theme.dart';
import 'package:afridicoaldealererp/core/security/pin_storage_service.dart';
import 'package:afridicoaldealererp/features/authentication/providers/pin_setup_provider.dart';
import 'package:afridicoaldealererp/features/authentication/ui/pin_setup_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('PinSetupScreen Widget Tests (CT-014)', () {
    late Map<String, String> inMemoryStorage;
    late PinStorageService pinService;

    setUp(() {
      inMemoryStorage = <String, String>{};
      FlutterSecureStorage.setMockInitialValues(inMemoryStorage);
      pinService = PinStorageService(storage: const FlutterSecureStorage());
    });

    Widget createWidget() {
      return ProviderScope(
        overrides: [pinStorageServiceProvider.overrideWithValue(pinService)],
        child: MaterialApp(theme: AppTheme.light, home: const PinSetupScreen()),
      );
    }

    testWidgets(
      'shows validation error when attempting to save with fewer than 6 digits',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(createWidget());
        await tester.pumpAndSettle();

        // Tap Save PIN without entering digits
        await tester.tap(find.text('Save PIN'));
        await tester.pumpAndSettle();

        expect(find.text('Please enter a 6-digit PIN.'), findsOneWidget);
      },
    );

    testWidgets('shows validation error when PINs do not match', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(createWidget());
      await tester.pumpAndSettle();

      // Find the two hidden TextFields for Create PIN and Confirm PIN
      final textFields = find.byType(TextField);
      expect(textFields, findsNWidgets(2));

      await tester.enterText(textFields.at(0), '123456');
      await tester.enterText(textFields.at(1), '654321');
      await tester.pumpAndSettle();

      await tester.tap(find.text('Save PIN'));
      await tester.pumpAndSettle();

      expect(find.text('PINs do not match. Please re-enter.'), findsOneWidget);
    });

    testWidgets('saves 6-digit PIN successfully and confirms device security', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(createWidget());
      await tester.pumpAndSettle();

      final textFields = find.byType(TextField);
      await tester.enterText(textFields.at(0), '987654');
      await tester.enterText(textFields.at(1), '987654');
      await tester.pumpAndSettle();

      await tester.tap(find.text('Save PIN'));
      await tester.pump();
      await tester.runAsync(() async {
        for (var i = 0; i < 150; i++) {
          if (await pinService.hasEnrolledPin()) break;
          await Future<void>.delayed(const Duration(milliseconds: 20));
        }
      });
      await tester.pumpAndSettle();

      // Verify PIN was saved in secure storage
      expect(await tester.runAsync(() => pinService.hasEnrolledPin()), isTrue);
      final verify = await tester.runAsync(
        () => pinService.verifyPin('987654'),
      );
      expect(verify, equals(PinVerificationResult.success));

      // Verify success snackbar appears
      expect(
        find.text('PIN successfully configured! Device secured.'),
        findsOneWidget,
      );
    });
  });
}
