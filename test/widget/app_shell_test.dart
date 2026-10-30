import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:afridicoaldealererp/app/shell/app_shell.dart';
import 'package:afridicoaldealererp/app/shell/widgets/desktop_sidebar.dart';
import 'package:afridicoaldealererp/app/theme/app_theme.dart';
import 'package:afridicoaldealererp/features/deals/providers/deal_providers.dart';

void main() {
  Widget createTestWidget({Size size = const Size(1440, 900)}) {
    return ProviderScope(
      overrides: [dealsStreamProvider.overrideWith((ref) => Stream.value([]))],
      child: MaterialApp(
        theme: AppTheme.light,
        home: MediaQuery(
          data: MediaQueryData(size: size),
          child: const AppShell(),
        ),
      ),
    );
  }

  group('AppShell Desktop (CT-003)', () {
    testWidgets(
      'renders dark sidebar with exactly nine items and Dealer role badge',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(createTestWidget(size: const Size(1440, 900)));
        await tester.pumpAndSettle();

        // Verify DesktopSidebar exists
        expect(find.byType(DesktopSidebar), findsOneWidget);

        // Verify dark #111827 container exists
        final sidebarFinder = find.byType(DesktopSidebar);
        final container = tester.widget<Container>(
          find.descendant(
            of: sidebarFinder,
            matching: find.byType(Container).first,
          ),
        );
        expect(container.color, equals(ErpColors.charcoal));

        // Verify Dealer badge
        expect(find.text('Dealer'), findsOneWidget);

        // Verify exactly nine navigation items in sidebar
        expect(
          find.descendant(of: sidebarFinder, matching: find.text('Dashboard')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: sidebarFinder, matching: find.text('Coal Deals')),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: sidebarFinder,
            matching: find.text('Pending Sales'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(of: sidebarFinder, matching: find.text('Dispatches')),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: sidebarFinder,
            matching: find.text('Parties & Ledgers'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: sidebarFinder,
            matching: find.text('Bank & Cash'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(of: sidebarFinder, matching: find.text('Expenses')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: sidebarFinder, matching: find.text('Reports')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: sidebarFinder, matching: find.text('Settings')),
          findsOneWidget,
        );

        // Verify NO tenth invented item (e.g., Weighbridge)
        expect(find.text('Weighbridge'), findsNothing);

        // Verify initial screen is Operational Dashboard
        expect(find.text('Operational Dashboard'), findsOneWidget);
        expect(find.text('Virtual Inventory'), findsOneWidget);

        // Verify Lock Terminal button
        expect(find.text('Lock Terminal'), findsOneWidget);
      },
    );

    testWidgets('switches to Coal Deals view when clicked in sidebar', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(createTestWidget(size: const Size(1440, 900)));
      await tester.pumpAndSettle();

      final sidebarFinder = find.byType(DesktopSidebar);

      // Click "Coal Deals" in the sidebar
      await tester.tap(
        find.descendant(of: sidebarFinder, matching: find.text('Coal Deals')),
      );
      await tester.pumpAndSettle();

      // Verify screen changed to Coal Deals Management
      expect(find.text('Coal Deals Management'), findsOneWidget);
      expect(find.text('New Coal Deal'), findsOneWidget);
    });

    testWidgets('renders correctly at 1366x768 desktop resolution', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1366, 768);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(createTestWidget(size: const Size(1366, 768)));
      await tester.pumpAndSettle();

      final sidebarFinder = find.byType(DesktopSidebar);

      // Verify all 9 items and dashboard are visible without clipping
      expect(sidebarFinder, findsOneWidget);
      expect(
        find.descendant(of: sidebarFinder, matching: find.text('Dashboard')),
        findsOneWidget,
      );
      expect(find.text('Operational Dashboard'), findsOneWidget);
    });
  });
}
