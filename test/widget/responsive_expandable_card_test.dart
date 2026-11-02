import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'package:afridicoaldealererp/app/theme/app_theme.dart';
import 'package:afridicoaldealererp/core/widgets/responsive_data_view.dart';

class _TestRecord {
  const _TestRecord({
    required this.id,
    required this.dealNumber,
    required this.partner,
    required this.date,
    required this.weight,
    required this.amount,
    required this.status,
    required this.truck,
    required this.rate,
  });

  final String id;
  final String dealNumber;
  final String partner;
  final String date;
  final String weight;
  final String amount;
  final String status;
  final String truck;
  final String rate;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final testItems = [
    const _TestRecord(
      id: 'rec-001',
      dealNumber: 'CD-1042',
      partner: 'Khan Coal Traders',
      date: '24 Oct 2026',
      weight: '30.000 MT',
      amount: 'Rs. 420,000',
      status: 'Completed',
      truck: 'PR-1234',
      rate: 'Rs. 14,000 / MT',
    ),
    const _TestRecord(
      id: 'rec-002',
      dealNumber: 'CD-1043',
      partner: 'Balochistan Mines Ltd',
      date: '25 Oct 2026',
      weight: '45.500 MT',
      amount: 'Rs. 637,000',
      status: 'Pending Sale',
      truck: 'KHI-5678',
      rate: 'Rs. 14,000 / MT',
    ),
  ];

  Widget buildTestHarness({
    required Size surfaceSize,
    required Widget child,
    bool disableAnimations = false,
  }) {
    return MediaQuery(
      data: MediaQueryData(
        size: surfaceSize,
        disableAnimations: disableAnimations,
      ),
      child: MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(body: child),
      ),
    );
  }

  group('ExpandableDataCard Widget Tests', () {
    testWidgets(
      'collapsed state displays only summary attributes and hides detail fields',
      (tester) async {
        final item = testItems[0];
        bool actionTriggered = false;

        await tester.binding.setSurfaceSize(const Size(400, 800));
        await tester.pumpWidget(
          buildTestHarness(
            surfaceSize: const Size(400, 800),
            child: SingleChildScrollView(
              child: ExpandableDataCard(
                key: const ValueKey('card_test_1'),
                leadingIcon: LucideIcons.fileText,
                title: item.dealNumber,
                subtitle: item.partner,
                primaryAmount: item.amount,
                statusBadge: CardStatusBadge(
                  label: item.status,
                  color: Colors.green,
                  backgroundColor: Colors.green.withValues(alpha: 0.1),
                ),
                summaryItems: [
                  CardSummaryItem(label: 'Date', value: item.date),
                  CardSummaryItem(label: 'Weight', value: item.weight),
                ],
                detailFields: [
                  CardDetailField(label: 'Truck Number', value: item.truck),
                  CardDetailField(label: 'Rate per MT', value: item.rate),
                  CardDetailField(
                    label: 'Net Weight',
                    value: item.weight,
                    isEmphasized: true,
                  ),
                ],
                actions: [
                  OutlinedButton.icon(
                    key: const ValueKey('view_action_btn'),
                    icon: const Icon(LucideIcons.eye, size: 14),
                    label: const Text('View Deal'),
                    onPressed: () => actionTriggered = true,
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Summary attributes must be visible
        expect(find.text('CD-1042'), findsOneWidget);
        expect(find.text('Khan Coal Traders'), findsOneWidget);
        expect(find.text('Rs. 420,000'), findsOneWidget);
        expect(find.text('Completed'), findsOneWidget);
        expect(find.textContaining('Date: '), findsOneWidget);
        expect(find.textContaining('24 Oct 2026'), findsOneWidget);

        // Secondary details must NOT be visible when collapsed
        expect(find.text('Truck Number'), findsNothing);
        expect(find.text('PR-1234'), findsNothing);
        expect(find.text('Rate per MT'), findsNothing);
        expect(find.byKey(const ValueKey('view_action_btn')), findsNothing);

        // Tap card to expand
        await tester.tap(find.byKey(const ValueKey('card_test_1')));
        await tester.pumpAndSettle();

        // Secondary details and action button must now be visible
        expect(find.text('Truck Number'), findsOneWidget);
        expect(find.text('PR-1234'), findsOneWidget);
        expect(find.text('Rate per MT'), findsOneWidget);
        expect(find.text('Rs. 14,000 / MT'), findsOneWidget);
        expect(find.byKey(const ValueKey('view_action_btn')), findsOneWidget);

        // Tap action button and verify callback
        await tester.tap(find.byKey(const ValueKey('view_action_btn')));
        expect(actionTriggered, isTrue);

        // Tap card header again to collapse
        await tester.tap(find.text('CD-1042'));
        await tester.pumpAndSettle();

        // Secondary details must be hidden again
        expect(find.text('Truck Number'), findsNothing);
        expect(find.byKey(const ValueKey('view_action_btn')), findsNothing);
      },
    );

    testWidgets(
      'renders without RenderFlex overflow on ultra-narrow 320px screens',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(320, 600));

        await tester.pumpWidget(
          buildTestHarness(
            surfaceSize: const Size(320, 600),
            child: SingleChildScrollView(
              child: ExpandableDataCard(
                leadingIcon: LucideIcons.fileText,
                title: 'CD-1042-EXTREMELY-LONG-DEAL-IDENTIFIER',
                subtitle:
                    'Balochistan International Coal Extraction Enterprise',
                primaryAmount: 'Rs. 4,200,000,000',
                statusBadge: const CardStatusBadge(
                  label: 'COMPLETED & VERIFIED',
                  color: Colors.green,
                ),
                summaryItems: const [
                  CardSummaryItem(
                    label: 'Destination Point',
                    value: 'Lucky Cement Plant No. 2, Pezu, Khyber Pakhtunkhwa',
                  ),
                ],
                detailFields: const [
                  CardDetailField(
                    label: 'Very Long Detail Label Field Description',
                    value: 'Very Detailed Explanatory Operational Value String',
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Expand
        await tester.tap(find.byType(ExpandableDataCard));
        await tester.pumpAndSettle();

        // Must succeed without throwing any RenderFlex overflow exceptions
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('ResponsiveDataView Breakpoint Adaptivity Tests', () {
    testWidgets('desktop width (>= 900px) renders desktop table view', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(1200, 800));
      await tester.pumpWidget(
        buildTestHarness(
          surfaceSize: const Size(1200, 800),
          child: ResponsiveDataView<_TestRecord>(
            items: testItems,
            tableBuilder: (context, items) => const KeyedSubtree(
              key: ValueKey('desktop_table_view'),
              child: Text('Desktop Table Rendered'),
            ),
            compactBuilder: (context, items) => const Text('Compact Layout'),
            cardBuilder: (context, item, index) =>
                Text('Card ${item.dealNumber}'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('desktop_table_view')), findsOneWidget);
      expect(find.text('Desktop Table Rendered'), findsOneWidget);
      expect(find.text('Compact Layout'), findsNothing);
      expect(find.text('Card CD-1042'), findsNothing);
    });

    testWidgets(
      'compact tablet width (600px - 899px) renders compact layout builder',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(750, 800));
        await tester.pumpWidget(
          buildTestHarness(
            surfaceSize: const Size(750, 800),
            child: ResponsiveDataView<_TestRecord>(
              items: testItems,
              tableBuilder: (context, items) =>
                  const Text('Desktop Table Rendered'),
              compactBuilder: (context, items) => const KeyedSubtree(
                key: ValueKey('compact_tablet_view'),
                child: Text('Compact Layout Rendered'),
              ),
              cardBuilder: (context, item, index) =>
                  Text('Card ${item.dealNumber}'),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('compact_tablet_view')),
          findsOneWidget,
        );
        expect(find.text('Compact Layout Rendered'), findsOneWidget);
        expect(find.text('Desktop Table Rendered'), findsNothing);
        expect(find.text('Card CD-1042'), findsNothing);
      },
    );

    testWidgets('mobile width (< 600px) renders expandable card builder list', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      await tester.pumpWidget(
        buildTestHarness(
          surfaceSize: const Size(390, 844),
          child: ResponsiveDataView<_TestRecord>(
            items: testItems,
            tableBuilder: (context, items) =>
                const Text('Desktop Table Rendered'),
            compactBuilder: (context, items) => const Text('Compact Layout'),
            cardBuilder: (context, item, index) => KeyedSubtree(
              key: ValueKey('card_${item.id}'),
              child: Text('Card ${item.dealNumber}'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Desktop Table Rendered'), findsNothing);
      expect(find.text('Compact Layout'), findsNothing);
      expect(find.byKey(const ValueKey('card_rec-001')), findsOneWidget);
      expect(find.byKey(const ValueKey('card_rec-002')), findsOneWidget);
      expect(find.text('Card CD-1042'), findsOneWidget);
      expect(find.text('Card CD-1043'), findsOneWidget);
    });

    testWidgets('empty state displays emptyBuilder widget', (tester) async {
      await tester.binding.setSurfaceSize(const Size(400, 800));
      await tester.pumpWidget(
        buildTestHarness(
          surfaceSize: const Size(400, 800),
          child: ResponsiveDataView<_TestRecord>(
            items: const [],
            emptyBuilder: (context) =>
                const Text('No records found empty state'),
            tableBuilder: (context, items) => const Text('Table'),
            cardBuilder: (context, item, index) => const Text('Card'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('No records found empty state'), findsOneWidget);
      expect(find.text('Table'), findsNothing);
      expect(find.text('Card'), findsNothing);
    });
  });
}
