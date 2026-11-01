import 'package:afridicoaldealererp/app/splash_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('splash displays supplied branding and advances its animation', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: SplashScreen()));
    expect(find.text('AFRIDI COAL DEALER'), findsOneWidget);
    expect(find.byType(Image), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 700));
    expect(
      tester
          .widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator))
          .value,
      greaterThan(0),
    );
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
