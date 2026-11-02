import 'package:afridicoaldealererp/features/authentication/ui/auth_window_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

void main() {
  for (final size in [
    const Size(390, 844),
    const Size(844, 390),
    const Size(599, 844),
    const Size(600, 844),
  ]) {
    testWidgets('window controls follow available display size ($size)', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SafeArea(
              child: Column(
                children: [
                  AuthWindowBar(),
                  Expanded(child: SizedBox()),
                ],
              ),
            ),
          ),
        ),
      );

      final visible = size.shortestSide >= 600;
      expect(
        tester.getSize(find.byType(AuthWindowBar)).height,
        visible ? 32 : 0,
      );
      expect(
        find.text('COAL TRADING ERP'),
        visible ? findsOneWidget : findsNothing,
      );
      for (final icon in [
        LucideIcons.minus,
        LucideIcons.square,
        LucideIcons.x,
      ]) {
        expect(find.byIcon(icon), visible ? findsOneWidget : findsNothing);
      }
      expect(tester.takeException(), isNull);
    });
  }
}
