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
import 'package:afridicoaldealererp/features/deals/ui/pending_sales_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final pendingDeal1 = Deal(
    id: DealId('11111111-1111-4111-8111-111111111111'),
    dealerId: 'dealer-1',
    dealNumber: 'D-DSK-000001',
    devicePrefix: 'DSK',
    localSequence: 1,
    status: DealStatus.pendingSale,
    purchaseDate: BusinessDate(2026, 10, 25),
    supplierName: 'Balochistan Coal Mining Co',
    purchasedWeight: WeightMt.fromMt(40.5),
    purchaseRatePaisaPerMt: 3500000,
    purchaseTotal: PkrAmount.fromRupees(1417500),
    truckPlate: 'TK-9988',
    driverName: 'Ahmed Khan',
    mineName: 'Pit 7 Chamalang',
    createdAt: DateTime(2026, 10, 25, 10, 0),
    updatedAt: DateTime(2026, 10, 25, 10, 30),
  );

  final pendingDeal2 = Deal(
    id: DealId('22222222-2222-4222-8222-222222222222'),
    dealerId: 'dealer-1',
    dealNumber: 'D-DSK-000002',
    devicePrefix: 'DSK',
    localSequence: 2,
    status: DealStatus.pendingSale,
    purchaseDate: BusinessDate(2026, 10, 26),
    supplierName: 'Sindh Lignite Corp',
    purchasedWeight: WeightMt.fromMt(50.0),
    purchaseRatePaisaPerMt: 3000000,
    purchaseTotal: PkrAmount.fromRupees(1500000),
    truckPlate: 'TRK-4455',
    driverName: 'Bilal Tariq',
    mineName: 'Lakhra Seam 2',
    createdAt: DateTime(2026, 10, 26, 11, 0),
    updatedAt: DateTime(2026, 10, 26, 11, 45),
  );

  Widget createWidget({
    List<Deal>? deals,
    void Function(Deal)? onFinalizeSale,
  }) {
    final list = deals ?? [pendingDeal1, pendingDeal2];

    return ProviderScope(
      overrides: [
        completeDealReversalCandidatesProvider.overrideWith((ref) async => []),
        pendingSalesStreamProvider.overrideWith((ref) => Stream.value(list)),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: PendingSalesScreen(onFinalizeSale: onFinalizeSale),
        ),
      ),
    );
  }

  group('PendingSalesScreen Widget Tests (CT-035)', () {
    testWidgets(
      'renders empty state illustration when zero pending sales exist',
      (tester) async {
        tester.view.physicalSize = const Size(800, 1000);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(createWidget(deals: []));
        await tester.pumpAndSettle();

        expect(find.text('Pending Sales Queue'), findsOneWidget);
        expect(find.text('No pending sales in queue'), findsOneWidget);
        expect(
          find.text(
            'All committed purchases have been finalized or no purchases exist.',
          ),
          findsOneWidget,
        );
        expect(find.text('View Coal Deals'), findsOneWidget);
      },
    );

    testWidgets(
      'renders pending sales with recorded purchase data, KPI summary, and badges',
      (tester) async {
        tester.view.physicalSize = const Size(800, 1000);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(createWidget());
        await tester.pumpAndSettle();

        // Header
        expect(find.text('Pending Sales Queue'), findsOneWidget);

        // KPI Summary cards
        expect(find.text('Pending Deals'), findsOneWidget);
        expect(find.text('2'), findsOneWidget); // 2 deals
        expect(find.text('Virtual Stock'), findsOneWidget);
        expect(find.text('90.500 MT'), findsOneWidget); // 40.5 + 50.0 = 90.5 MT
        expect(find.text('Inventory Basis'), findsOneWidget);
        expect(
          find.text('Rs 2,917,500.00'),
          findsOneWidget,
        ); // 1,417,500 + 1,500,000

        // Deals rendered with deal number and status badge
        expect(find.text('D-DSK-000001'), findsOneWidget);
        expect(find.text('D-DSK-000002'), findsOneWidget);
        expect(find.text('Pending Sale'), findsNWidgets(2));

        // Recorded details rendered
        expect(find.text('Balochistan Coal Mining Co'), findsOneWidget);
        expect(find.text('Sindh Lignite Corp'), findsOneWidget);
        expect(find.text('40.500 MT'), findsOneWidget);
        expect(find.text('50.000 MT'), findsOneWidget);
        expect(find.text('35000 PKR/MT'), findsOneWidget);
        expect(find.text('30000 PKR/MT'), findsOneWidget);
        expect(find.text('Rs 1,417,500.00'), findsOneWidget);
        expect(find.text('Rs 1,500,000.00'), findsOneWidget);
        expect(find.text('TK-9988'), findsOneWidget);
        expect(find.text('TRK-4455'), findsOneWidget);
        expect(find.text('Ahmed Khan'), findsOneWidget);
        expect(find.text('Bilal Tariq'), findsOneWidget);
        expect(find.text('Pit 7 Chamalang'), findsOneWidget);
        expect(find.text('Lakhra Seam 2'), findsOneWidget);

        // Invariant notice
        expect(
          find.textContaining('Virtual Inventory active'),
          findsNWidgets(2),
        );

        // Link to completion: Finalize Sale buttons
        expect(
          find.widgetWithText(ElevatedButton, 'Finalize Sale'),
          findsNWidgets(2),
        );
      },
    );

    testWidgets(
      'CT-035 Acceptance: strictly NO customer, sale price, or profit is fabricated',
      (tester) async {
        tester.view.physicalSize = const Size(800, 1000);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(createWidget());
        await tester.pumpAndSettle();

        // Invariant check: No customer or sale figures rendered
        expect(find.textContaining('Customer:'), findsNothing);
        expect(find.textContaining('Estimated Sale'), findsNothing);
        expect(find.textContaining('Expected Profit'), findsNothing);
        expect(find.textContaining('Margin:'), findsNothing);
        expect(find.textContaining('Net Profit'), findsNothing);
      },
    );

    testWidgets(
      'searches pending sales by deal number, supplier, truck, driver, and mine',
      (tester) async {
        tester.view.physicalSize = const Size(800, 1000);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(createWidget());
        await tester.pumpAndSettle();

        final searchField = find.byType(TextField);

        // 1. Search by truck plate
        await tester.enterText(searchField, 'TK-9988');
        await tester.pumpAndSettle();

        expect(find.text('D-DSK-000001'), findsOneWidget);
        expect(find.text('D-DSK-000002'), findsNothing);

        // 2. Search by driver name
        await tester.enterText(searchField, 'Bilal');
        await tester.pumpAndSettle();

        expect(find.text('D-DSK-000001'), findsNothing);
        expect(find.text('D-DSK-000002'), findsOneWidget);

        // 3. Search by mine name
        await tester.enterText(searchField, 'Chamalang');
        await tester.pumpAndSettle();

        expect(find.text('D-DSK-000001'), findsOneWidget);
        expect(find.text('D-DSK-000002'), findsNothing);

        // 4. Search no match -> shows empty filter state
        await tester.enterText(searchField, 'Unmatched');
        await tester.pumpAndSettle();

        expect(find.text('No pending sales match your search'), findsOneWidget);
        expect(find.text('Reset Filters'), findsOneWidget);

        // 5. Tap Reset Filters
        await tester.tap(find.text('Reset Filters'));
        await tester.pumpAndSettle();

        expect(find.text('D-DSK-000001'), findsOneWidget);
        expect(find.text('D-DSK-000002'), findsOneWidget);
      },
    );

    testWidgets('tapping Finalize Sale triggers completion workflow', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(800, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      Deal? finalizeDeal;
      await tester.pumpWidget(
        createWidget(onFinalizeSale: (deal) => finalizeDeal = deal),
      );
      await tester.pumpAndSettle();

      // Tap Finalize Sale on deal 1
      await tester.ensureVisible(
        find.widgetWithText(ElevatedButton, 'Finalize Sale').first,
      );
      await tester.tap(
        find.widgetWithText(ElevatedButton, 'Finalize Sale').first,
      );
      await tester.pumpAndSettle();

      expect(finalizeDeal, isNotNull);
      expect(finalizeDeal!.dealNumber, equals('D-DSK-000001'));
    });
  });
}
