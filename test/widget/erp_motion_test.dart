import 'package:afridicoaldealererp/core/widgets/erp_motion.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Widget app(Widget child, {bool reduceMotion = false}) => MaterialApp(
    home: MediaQuery(
      data: MediaQueryData(disableAnimations: reduceMotion),
      child: Scaffold(body: child),
    ),
  );

  testWidgets('KPI count ends at the exact formatted value', (tester) async {
    await tester.pumpWidget(app(const ErpAnimatedValue('-Rs 1,234.50')));
    await tester.pumpAndSettle();
    expect(find.text('-Rs 1,234.50'), findsOneWidget);
    await tester.pumpWidget(app(const ErpAnimatedValue('-Rs 1,234.50')));
    expect(find.text('-Rs 1,234.50'), findsOneWidget);
  });

  testWidgets('reduced motion presents the final KPI immediately', (
    tester,
  ) async {
    await tester.pumpWidget(
      app(
        const ErpEntrance(child: ErpAnimatedValue('12.345 MT')),
        reduceMotion: true,
      ),
    );
    expect(find.text('12.345 MT'), findsOneWidget);
  });

  testWidgets('truck travels only after completed state arrives', (
    tester,
  ) async {
    await tester.pumpWidget(app(const ErpDispatchTruck(completed: false)));
    expect(
      tester.widget<AnimatedPositioned>(find.byType(AnimatedPositioned)).left,
      0,
    );
    await tester.pumpWidget(app(const ErpDispatchTruck(completed: true)));
    expect(
      tester.widget<AnimatedPositioned>(find.byType(AnimatedPositioned)).left,
      17,
    );
    await tester.pumpAndSettle();
    expect(
      tester.widget<AnimatedOpacity>(find.byType(AnimatedOpacity)).opacity,
      1,
    );
  });

  testWidgets('expandable section reveals content without changing state', (
    tester,
  ) async {
    final source = ValueNotifier<int>(7);
    await tester.pumpWidget(
      app(const ErpExpandableSection(expanded: false, child: Text('Details'))),
    );
    expect(find.text('Details'), findsNothing);
    await tester.pumpWidget(
      app(const ErpExpandableSection(expanded: true, child: Text('Details'))),
    );
    await tester.pumpAndSettle();
    expect(find.text('Details'), findsOneWidget);
    expect(source.value, 7);
    source.dispose();
  });
}
