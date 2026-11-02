import 'package:afridicoaldealererp/features/authentication/ui/pin_unlock_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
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
}
