import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/app/theme/app_theme.dart';
import 'package:afridicoaldealererp/core/identity/identifiers.dart';
import 'package:afridicoaldealererp/core/types/business_date.dart';
import 'package:afridicoaldealererp/core/types/pkr_amount.dart';
import 'package:afridicoaldealererp/core/types/weight_mt.dart';
import 'package:afridicoaldealererp/features/deals/models/deal_status.dart';
import 'package:afridicoaldealererp/features/reports/providers/profitability_report_providers.dart';
import 'package:afridicoaldealererp/features/reports/ui/profitability_report_screen.dart';

class FakeProfitabilityReportService extends Fake
    implements ProfitabilityReportService {
  @override
  String generateCsvReport({
    required BusinessProfitAndLossProjection pnl,
    required List<DealProfitabilityProjection> deals,
  }) {
    return 'CSV_HEADER\nD-DSK-000001,1500000,1100000,400000\nTOTALS';
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final testPnl = BusinessProfitAndLossProjection(
    totalRevenue: PkrAmount.fromRupees(1500000),
    coalPurchaseCogs: PkrAmount.fromRupees(1000000),
    directExpensesCogs: PkrAmount.fromRupees(100000),
    totalCogs: PkrAmount.fromRupees(1100000),
    grossProfit: PkrAmount.fromRupees(400000),
    grossMarginPercent: 26.7,
    generalOperatingExpenses: PkrAmount.fromRupees(60000),
    recognizedShortageLoss: const PkrAmount.zero(),
    netOperatingProfit: PkrAmount.fromRupees(340000),
    netMarginPercent: 22.7,
    ownerDrawings: PkrAmount.fromRupees(80000),
    unsoldInventoryCostBasis: PkrAmount.fromRupees(900000),
    finalizedDealsCount: 2,
    pendingDealsCount: 1,
  );

  final testDeals = [
    DealProfitabilityProjection(
      dealId: DealId('11111111-1111-4111-8111-111111111111'),
      dealNumber: 'D-DSK-000001',
      status: DealStatus.completed,
      isFinalized: true,
      purchaseDate: const BusinessDate(2026, 10, 1),
      saleDate: const BusinessDate(2026, 10, 10),
      purchasedWeight: WeightMt.fromMt(40.0),
      soldWeight: WeightMt.fromMt(39.5),
      purchaseCost: PkrAmount.fromRupees(1000000),
      directExpenses: PkrAmount.fromRupees(100000),
      totalLandedCogs: PkrAmount.fromRupees(1100000),
      revenue: PkrAmount.fromRupees(1500000),
      grossProfit: PkrAmount.fromRupees(400000),
      grossMarginPercent: 26.7,
      weightVarianceKg: -500,
      shortageMt: 0.5,
    ),
    DealProfitabilityProjection(
      dealId: DealId('22222222-2222-4222-8222-222222222222'),
      dealNumber: 'D-DSK-000002',
      status: DealStatus.pendingSale,
      isFinalized: false,
      purchaseDate: const BusinessDate(2026, 10, 15),
      purchasedWeight: WeightMt.fromMt(30.0),
      purchaseCost: PkrAmount.fromRupees(900000),
      directExpenses: const PkrAmount.zero(),
      totalLandedCogs: PkrAmount.fromRupees(900000),
    ),
  ];

  Widget createWidget({
    BusinessProfitAndLossProjection? pnl,
    List<DealProfitabilityProjection>? deals,
  }) {
    return ProviderScope(
      overrides: [
        profitabilityReportServiceProvider.overrideWithValue(
          FakeProfitabilityReportService(),
        ),
        businessProfitAndLossStreamProvider.overrideWith(
          (ref, filter) => Stream.value(pnl ?? testPnl),
        ),
        dealsProfitabilityStreamProvider.overrideWith(
          (ref, filter) => Stream.value(deals ?? testDeals),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: const Scaffold(
          body: Center(
            child: SizedBox(
              width: 1100,
              height: 820,
              child: ProfitabilityReportScreen(),
            ),
          ),
        ),
      ),
    );
  }

  group('ProfitabilityReportScreen Widget Tests (CT-059 / Screen 25)', () {
    testWidgets(
      'renders executive summary cards and income statement schedule',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(createWidget());
        await tester.pumpAndSettle();

        // Verify Header
        expect(
          find.text('Deal Profitability & Period Income Statement'),
          findsOneWidget,
        );
        expect(find.textContaining('Realized coal revenue'), findsOneWidget);

        // Verify Executive KPI Cards
        expect(find.text('Realized Revenue'), findsOneWidget);
        expect(find.text('Full Trading Cost'), findsOneWidget);
        expect(find.text('Trading Profit'), findsWidgets);
        expect(find.text('Operating Overhead'), findsOneWidget);
        expect(find.text('Net Operating Profit'), findsWidgets);

        // Verify Income Statement Schedule
        expect(find.text('1. Operating Sales Revenue'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text('2. Cost of Goods Sold (Landed Attributable Basis)'),
          200,
        );
        expect(
          find.text('2. Cost of Goods Sold (Landed Attributable Basis)'),
          findsOneWidget,
        );
        await tester.scrollUntilVisible(
          find.textContaining('GROSS PROFIT (26.7% Gross Margin)'),
          200,
        );
        expect(
          find.textContaining('GROSS PROFIT (26.7% Gross Margin)'),
          findsOneWidget,
        );

        await tester.scrollUntilVisible(
          find.textContaining('NET OPERATING PROFIT'),
          200,
        );
        expect(
          find.textContaining('NET OPERATING PROFIT (22.7% Operating Margin)'),
          findsOneWidget,
        );

        await tester.scrollUntilVisible(
          find.textContaining('Owner Personal Drawings'),
          200,
        );
        expect(find.textContaining('Owner Personal Drawings'), findsOneWidget);
      },
    );

    testWidgets(
      'switching to Deal Profitability Ledger displays deal table rows',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(createWidget());
        await tester.pumpAndSettle();

        // Switch to "Deal Profitability Ledger"
        await tester.tap(find.text('Deal Profitability Ledger'));
        await tester.pumpAndSettle();

        // Table Headers
        expect(find.text('Deal #'), findsOneWidget);
        expect(find.text('Purchased MT'), findsOneWidget);
        expect(find.text('Sold MT'), findsOneWidget);
        expect(find.text('Trading Profit'), findsWidgets);

        // Table Data
        expect(find.text('D-DSK-000001'), findsOneWidget);
        expect(find.text('Completed'), findsOneWidget);
        expect(find.text('Rs 400,000.00'), findsWidgets);
        expect(find.text('26.7%'), findsOneWidget);

        // Pending deal data (no fabricated revenue or profit)
        expect(find.text('D-DSK-000002'), findsOneWidget);
        expect(find.text('Pending Sale'), findsOneWidget);
        expect(
          find.text('Pending'),
          findsWidgets,
        ); // Revenue and Gross Profit pending
      },
    );

    testWidgets('allows clicking filter chips without errors', (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(createWidget());
      await tester.pumpAndSettle();

      // Tap "This Month"
      await tester.tap(find.text('This Month'));
      await tester.pumpAndSettle();

      // Tap "Last 30 Days"
      await tester.tap(find.text('Last 30 Days'));
      await tester.pumpAndSettle();

      // Tap "All Time"
      await tester.tap(find.text('All Time'));
      await tester.pumpAndSettle();

      expect(
        find.text('Deal Profitability & Period Income Statement'),
        findsOneWidget,
      );
    });

    testWidgets(
      'export CSV button shows snackbar confirmation without mutations (CT-071)',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(createWidget());
        await tester.pumpAndSettle();

        final exportBtn = find.byTooltip('Export CSV (Pure Read)');
        expect(exportBtn, findsOneWidget);

        await tester.tap(exportBtn);
        await tester.pump();

        expect(
          find.textContaining('Exported Income Statement & 2 deals to CSV'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'renders ExpandableDataCard on mobile viewport in Deal Profitability Ledger',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(createWidget());
        await tester.pumpAndSettle();

        // Switch to "Deal Profitability Ledger"
        await tester.tap(find.text('Deal Profitability Ledger'));
        await tester.pumpAndSettle();

        // DataTable should not be present on mobile
        expect(find.byType(DataTable), findsNothing);

        // ExpandableDataCards should be rendered
        expect(
          find.byKey(
            ValueKey('profitability_card_${testDeals[0].dealId.value}'),
          ),
          findsOneWidget,
        );
        expect(
          find.byKey(
            ValueKey('profitability_card_${testDeals[1].dealId.value}'),
          ),
          findsOneWidget,
        );

        // Ensure card is visible and tap to expand details
        final firstCard = find.byKey(
          ValueKey('profitability_card_${testDeals[0].dealId.value}'),
        );
        await tester.ensureVisible(firstCard);
        await tester.pumpAndSettle();
        await tester.tap(firstCard);
        await tester.pumpAndSettle();

        // Check expanded details
        expect(find.text('Purchased MT'), findsOneWidget);
        expect(find.text('Landed COGS'), findsWidgets);
        expect(
          find.byKey(
            ValueKey('view_deal_profitability_${testDeals[0].dealId.value}'),
          ),
          findsOneWidget,
        );
      },
    );
  });
}
