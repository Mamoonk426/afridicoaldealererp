import 'package:afridicoaldealererp/core/accounting/financial_reversal_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/app/theme/app_theme.dart';
import 'package:afridicoaldealererp/core/identity/identifiers.dart';
import 'package:afridicoaldealererp/core/types/business_date.dart';
import 'package:afridicoaldealererp/core/types/pkr_amount.dart';
import 'package:afridicoaldealererp/core/types/weight_mt.dart';
import 'package:afridicoaldealererp/features/deals/providers/deal_providers.dart';
import 'package:afridicoaldealererp/features/deals/ui/deals_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final deal1 = Deal(
    id: DealId('11111111-1111-4111-8111-111111111111'),
    dealerId: 'dealer-1',
    dealNumber: 'D-DSK-000001',
    devicePrefix: 'DSK',
    localSequence: 1,
    status: DealStatus.draft,
    purchaseDate: BusinessDate(2026, 10, 20),
    supplierName: 'Quetta Mines',
    purchasedWeight: WeightMt.fromMt(40.0),
    purchaseTotal: PkrAmount.fromRupees(1400000),
    createdAt: DateTime(2026, 10, 20, 9, 0),
    updatedAt: DateTime(2026, 10, 20, 9, 0),
  );

  final deal2 = Deal(
    id: DealId('22222222-2222-4222-8222-222222222222'),
    dealerId: 'dealer-1',
    dealNumber: 'D-DSK-000002',
    devicePrefix: 'DSK',
    localSequence: 2,
    status: DealStatus.pendingSale,
    purchaseDate: BusinessDate(2026, 10, 25),
    supplierName: 'Sindh Lignite Corp',
    purchasedWeight: WeightMt.fromMt(50.0),
    purchaseTotal: PkrAmount.fromRupees(1500000),
    createdAt: DateTime(2026, 10, 25, 10, 0),
    updatedAt: DateTime(2026, 10, 25, 10, 0),
  );

  final deal3 = Deal(
    id: DealId('33333333-3333-4333-8333-333333333333'),
    dealerId: 'dealer-1',
    dealNumber: 'D-DSK-000003',
    devicePrefix: 'DSK',
    localSequence: 3,
    status: DealStatus.completed,
    purchaseDate: BusinessDate(2026, 10, 26),
    supplierName: 'Chamalang Pit',
    customerName: 'Alpha Steel Mills',
    purchasedWeight: WeightMt.fromMt(35.0),
    purchaseTotal: PkrAmount.fromRupees(1225000),
    soldWeight: WeightMt.fromMt(34.8),
    saleTotal: PkrAmount.fromRupees(1566000),
    createdAt: DateTime(2026, 10, 26, 11, 0),
    updatedAt: DateTime(2026, 10, 26, 11, 0),
  );

  final reversedDeal = Deal(
    id: DealId('44444444-4444-4444-8444-444444444444'),
    dealerId: 'dealer-1',
    dealNumber: 'D-MOB-000004',
    devicePrefix: 'MOB',
    localSequence: 4,
    status: DealStatus.reversed,
    isReversed: true,
    reversalReason: 'Customer sale cancelled by agreement',
    purchaseDate: BusinessDate(2026, 10, 27),
    supplierName: 'Reversed Supplier',
    customerName: 'Reversed Customer',
    purchasedWeight: WeightMt.fromMt(30),
    purchaseTotal: PkrAmount.fromRupees(900000),
    soldWeight: WeightMt.fromMt(30),
    saleTotal: PkrAmount.fromRupees(1200000),
    createdAt: DateTime(2026, 10, 27, 11),
    updatedAt: DateTime(2026, 10, 28, 11),
  );

  Widget createWidget({List<Deal>? deals}) {
    final list = deals ?? [deal1, deal2, deal3];

    return ProviderScope(
      overrides: [
        completeDealReversalCandidatesProvider.overrideWith((ref) async => []),
        dealsStreamProvider.overrideWith((ref) => Stream.value(list)),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: const Scaffold(body: DealsScreen()),
      ),
    );
  }

  group('DealsScreen Widget Tests (CT-029 & CT-034)', () {
    testWidgets(
      'renders deals list with deal numbers, dates, and status badges',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(createWidget());
        await tester.pumpAndSettle();

        expect(find.text('Coal Deals Management'), findsOneWidget);
        expect(find.text('New Coal Deal'), findsOneWidget);

        // Verify deals rendered
        expect(find.text('D-DSK-000001'), findsOneWidget);
        expect(find.text('D-DSK-000002'), findsOneWidget);
        expect(find.text('D-DSK-000003'), findsOneWidget);

        // Verify filter counts
        expect(find.text('All Deals (3)'), findsOneWidget);
        expect(find.text('Drafts (1)'), findsOneWidget);
        expect(find.text('Pending Sale (1)'), findsOneWidget);
        expect(find.text('Completed (1)'), findsOneWidget);

        // Verify badges
        expect(find.text('Draft (Unposted)'), findsOneWidget);
        expect(find.text('Pending Sale'), findsOneWidget);
        expect(find.text('Completed'), findsOneWidget);

        // Verify recorded purchase dates and suppliers are displayed (CT-034)
        expect(find.text('2026-10-20'), findsOneWidget);
        expect(find.text('2026-10-25'), findsOneWidget);
        expect(find.text('2026-10-26'), findsOneWidget);
        expect(find.text('Quetta Mines'), findsOneWidget);
        expect(find.text('Sindh Lignite Corp'), findsOneWidget);
        expect(find.text('Alpha Steel Mills'), findsOneWidget);
      },
    );

    testWidgets('renders empty state illustration when zero deals exist', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(createWidget(deals: []));
      await tester.pumpAndSettle();

      expect(find.text('No coal deals registered yet'), findsOneWidget);
      expect(
        find.textContaining(
          'Each deal records one purchase with permanent sequence',
        ),
        findsOneWidget,
      );
    });

    for (final size in [const Size(1440, 900), const Size(360, 800)]) {
      testWidgets(
        'shows and filters a reversed deal at ${size.width.toInt()}px',
        (tester) async {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);

          await tester.pumpWidget(createWidget(deals: [reversedDeal]));
          await tester.pumpAndSettle();

          expect(find.text('D-MOB-000004'), findsOneWidget);
          expect(find.text('Reversed (1)'), findsOneWidget);
          expect(find.text('Reversed'), findsOneWidget);

          await tester.ensureVisible(find.text('Reversed (1)'));
          await tester.tap(find.text('Reversed (1)'));
          await tester.pumpAndSettle();
          expect(find.text('D-MOB-000004'), findsOneWidget);
        },
      );
    }

    testWidgets(
      'filters deals by status tabs (Drafts, Pending Sale, Completed, All Deals)',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(createWidget());
        await tester.pumpAndSettle();

        // 1. Tap Drafts tab
        await tester.tap(find.text('Drafts (1)'));
        await tester.pumpAndSettle();

        expect(find.text('D-DSK-000001'), findsOneWidget);
        expect(find.text('D-DSK-000002'), findsNothing);
        expect(find.text('D-DSK-000003'), findsNothing);

        // 2. Tap Pending Sale tab
        await tester.tap(find.text('Pending Sale (1)'));
        await tester.pumpAndSettle();

        expect(find.text('D-DSK-000001'), findsNothing);
        expect(find.text('D-DSK-000002'), findsOneWidget);
        expect(find.text('D-DSK-000003'), findsNothing);

        // 3. Tap Completed tab
        await tester.tap(find.text('Completed (1)'));
        await tester.pumpAndSettle();

        expect(find.text('D-DSK-000001'), findsNothing);
        expect(find.text('D-DSK-000002'), findsNothing);
        expect(find.text('D-DSK-000003'), findsOneWidget);

        // 4. Tap All Deals tab
        await tester.tap(find.text('All Deals (3)'));
        await tester.pumpAndSettle();

        expect(find.text('D-DSK-000001'), findsOneWidget);
        expect(find.text('D-DSK-000002'), findsOneWidget);
        expect(find.text('D-DSK-000003'), findsOneWidget);
      },
    );

    testWidgets(
      'searches deals by deal number, supplier name, and customer name',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(createWidget());
        await tester.pumpAndSettle();

        final searchField = find.byType(TextField);

        // 1. Search by deal number substring
        await tester.enterText(searchField, '000002');
        await tester.pumpAndSettle();

        expect(find.text('D-DSK-000001'), findsNothing);
        expect(find.text('D-DSK-000002'), findsOneWidget);
        expect(find.text('D-DSK-000003'), findsNothing);

        // 2. Search by supplier name
        await tester.enterText(searchField, 'Quetta');
        await tester.pumpAndSettle();

        expect(find.text('D-DSK-000001'), findsOneWidget);
        expect(find.text('D-DSK-000002'), findsNothing);
        expect(find.text('D-DSK-000003'), findsNothing);

        // 3. Search by customer name
        await tester.enterText(searchField, 'Alpha Steel');
        await tester.pumpAndSettle();

        expect(find.text('D-DSK-000001'), findsNothing);
        expect(find.text('D-DSK-000002'), findsNothing);
        expect(find.text('D-DSK-000003'), findsOneWidget);

        // 4. Search with no matches -> displays clean empty state
        await tester.enterText(searchField, 'Unknown Entity');
        await tester.pumpAndSettle();

        expect(find.text('No coal deals match your filter'), findsOneWidget);
        expect(find.text('Reset Filters'), findsOneWidget);

        // 5. Tap Reset Filters -> resets search and restores list
        await tester.tap(find.text('Reset Filters'));
        await tester.pumpAndSettle();

        expect(find.text('D-DSK-000001'), findsOneWidget);
        expect(find.text('D-DSK-000002'), findsOneWidget);
        expect(find.text('D-DSK-000003'), findsOneWidget);
      },
    );
  });
}
