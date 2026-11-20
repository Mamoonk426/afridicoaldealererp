import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/app/shell/erp_workflow_screen.dart';
import 'package:afridicoaldealererp/app/theme/app_theme.dart';

void main() {
  for (final width in [320.0, 390.0, 1366.0]) {
    testWidgets('detail content has no duplicate title bar at $width', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => Navigator.of(context).push<void>(
                  MaterialPageRoute<void>(
                    builder: (_) => const ErpWorkflowScreen(
                      title: 'Make payment',
                      showTitle: false,
                      child: Text('Make Payment Voucher'),
                    ),
                  ),
                ),
                child: const Text('Open form'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open form'));
      await tester.pumpAndSettle();

      expect(find.byType(AppBar), findsNothing);
      expect(find.byType(BackButton), findsOneWidget);
      expect(find.text('Make payment'), findsNothing);
      expect(find.text('Make Payment Voucher'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.text('Open form'), findsOneWidget);
    });

    testWidgets('report retains title and actions without app bar at $width', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      var exports = 0;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: ErpContentScaffold(
            heading: const Text('Coal Purchase Report'),
            actions: [
              IconButton(
                tooltip: 'Export CSV',
                onPressed: () => exports++,
                icon: const Icon(Icons.download),
              ),
              IconButton(
                tooltip: 'Print report',
                onPressed: () {},
                icon: const Icon(Icons.print),
              ),
            ],
            body: const Text('Report rows'),
          ),
        ),
      );

      expect(find.byType(AppBar), findsNothing);
      expect(find.text('Coal Purchase Report'), findsOneWidget);
      expect(find.text('Report rows'), findsOneWidget);
      await tester.tap(find.byTooltip('Export CSV'));
      expect(exports, 1);
      expect(find.byTooltip('Print report'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
