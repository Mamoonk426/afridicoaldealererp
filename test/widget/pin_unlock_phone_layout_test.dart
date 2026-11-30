import 'package:afridicoaldealererp/core/security/pin_storage_service.dart';
import 'package:afridicoaldealererp/features/authentication/providers/pin_setup_provider.dart';
import 'package:afridicoaldealererp/features/authentication/ui/pin_unlock_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

void main() {
  testWidgets('PIN slots and keypad fit a narrow phone', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const ProviderScope(child: MaterialApp(home: PinUnlockScreen())),
    );
    await tester.pumpAndSettle();

    final slots = [
      for (var index = 0; index < 6; index++)
        find.byKey(ValueKey('pin_slot_$index')),
    ];
    for (final slot in slots) {
      expect(slot, findsOneWidget);
      expect(tester.getTopLeft(slot).dy, tester.getTopLeft(slots.first).dy);
    }
    expect(tester.getTopRight(slots.last).dx, lessThanOrEqualTo(360));
    for (var digit = 0; digit <= 9; digit++) {
      final key = find.text('$digit');
      expect(key, findsOneWidget);
      expect(
        tester.getTopLeft(key).dy,
        greaterThan(tester.getBottomLeft(slots.first).dy),
      );
      expect(tester.getBottomRight(key).dy, lessThan(800));
    }
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('1'));
    await tester.pump();
    expect(
      find.descendant(
        of: slots.first,
        matching: find.byIcon(LucideIcons.circle),
      ),
      findsOneWidget,
    );
  });

  testWidgets('keypad remains reachable with a phone keyboard open', (
    tester,
  ) async {
    // A 300 px keyboard leaves roughly 500 px of usable screen height.
    tester.view.physicalSize = const Size(360, 500);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const ProviderScope(child: MaterialApp(home: PinUnlockScreen())),
    );
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('0'));
    await tester.pumpAndSettle();
    expect(tester.getBottomRight(find.text('0')).dy, lessThan(500));
    await tester.tap(find.text('0'));
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'shows recovery button and disables keypad when needsRecovery is true',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      FlutterSecureStorage.setMockInitialValues({
        'local_pin_hash':
            'v2:pbkdf2_sha256:50000:00112233445566778899aabbccddeeff:badhex',
      });
      final pinService = PinStorageService(
        storage: const FlutterSecureStorage(),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [pinStorageServiceProvider.overrideWithValue(pinService)],
          child: const MaterialApp(home: PinUnlockScreen()),
        ),
      );
      await tester.pumpAndSettle();

      // Recovery button is hidden initially before verification detects corrupt verifier
      expect(find.text('Recover PIN via Account Password'), findsNothing);

      // Enter 6 digits and tap Unlock
      for (final digit in ['1', '2', '3', '4', '5', '6']) {
        await tester.tap(find.text(digit));
        await tester.pump();
      }
      await tester.tap(find.text('Unlock'));
      await tester.pumpAndSettle();

      // Recovery prompt and button are shown; keypad and unlock button are disabled
      expect(find.text('Recover PIN via Account Password'), findsOneWidget);
      expect(
        find.text(
          'Saved PIN data could not be read. Please recover your PIN with your account password.',
        ),
        findsOneWidget,
      );

      for (var digit = 0; digit <= 9; digit++) {
        final button = tester.widget<OutlinedButton>(
          find.ancestor(
            of: find.text('$digit'),
            matching: find.byType(OutlinedButton),
          ),
        );
        expect(button.onPressed, isNull);
      }
      final backspaceButton = tester.widget<OutlinedButton>(
        find.ancestor(
          of: find.byIcon(LucideIcons.delete),
          matching: find.byType(OutlinedButton),
        ),
      );
      expect(backspaceButton.onPressed, isNull);

      final unlockButton = tester.widget<ElevatedButton>(
        find.ancestor(
          of: find.text('Unlock'),
          matching: find.byType(ElevatedButton),
        ),
      );
      expect(unlockButton.onPressed, isNull);

      // Tapping a disabled key must not populate any PIN slot
      await tester.tap(find.text('1'));
      await tester.pump();
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('pin_slot_0')),
          matching: find.byIcon(LucideIcons.circle),
        ),
        findsNothing,
      );
    },
  );
}
