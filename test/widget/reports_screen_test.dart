import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/app/theme/app_theme.dart';
import 'package:afridicoaldealererp/core/accounting/projections_providers.dart';
import 'package:afridicoaldealererp/core/types/pkr_amount.dart';
import 'package:afridicoaldealererp/features/parties/providers/party_providers.dart';
import 'package:afridicoaldealererp/features/reports/providers/bank_cash_report_providers.dart';
import 'package:afridicoaldealererp/features/reports/providers/dispatch_report_providers.dart';
import 'package:afridicoaldealererp/features/reports/providers/expense_report_providers.dart';
import 'package:afridicoaldealererp/features/reports/providers/party_ledger_report_providers.dart';
import 'package:afridicoaldealererp/features/reports/providers/pending_sale_report_providers.dart';
import 'package:afridicoaldealererp/features/reports/providers/purchase_report_providers.dart';
import 'package:afridicoaldealererp/features/reports/providers/sales_report_providers.dart';
import 'package:afridicoaldealererp/features/reports/ui/reports_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final emptyPnl = BusinessProfitAndLossProjection(
    totalRevenue: const PkrAmount.zero(),
    coalPurchaseCogs: const PkrAmount.zero(),
    directExpensesCogs: const PkrAmount.zero(),
    totalCogs: const PkrAmount.zero(),
    grossProfit: const PkrAmount.zero(),
    grossMarginPercent: 0.0,
    generalOperatingExpenses: const PkrAmount.zero(),
    recognizedShortageLoss: const PkrAmount.zero(),
    netOperatingProfit: const PkrAmount.zero(),
    netMarginPercent: 0.0,
    ownerDrawings: const PkrAmount.zero(),
    unsoldInventoryCostBasis: const PkrAmount.zero(),
    finalizedDealsCount: 0,
    pendingDealsCount: 0,
  );

  Widget createWidget() {
    return ProviderScope(
      overrides: [
        businessProfitAndLossStreamProvider.overrideWith(
          (ref, filter) => Stream.value(emptyPnl),
        ),
        dealsProfitabilityStreamProvider.overrideWith(
          (ref, filter) => Stream.value(const []),
        ),
        dispatchReportStreamProvider.overrideWith(
          (ref, filter) => Stream.value((
            items: const <DispatchWeighmentReportItem>[],
            summary: DispatchWeighmentReportSummary.fromItems(const []),
          )),
        ),
        purchaseReportStreamProvider.overrideWith(
          (ref, filter) => Stream.value((
            items: const <PurchaseReportItem>[],
            summary: PurchaseReportSummary.fromItems(const []),
          )),
        ),
        salesReportStreamProvider.overrideWith(
          (ref, filter) => Stream.value((
            items: const <SalesReportItem>[],
            summary: SalesReportSummary.fromItems(const []),
          )),
        ),
        pendingSaleReportStreamProvider.overrideWith(
          (ref, filter) => Stream.value((
            items: const <PendingSaleReportItem>[],
            summary: PendingSaleReportSummary.fromItems(const []),
          )),
        ),
        allPartiesSummaryStreamProvider.overrideWith(
          (ref, filter) => Stream.value((
            items: const <PartyBalanceSummaryItem>[],
            summary: DealershipPartyLedgerSummary.empty,
          )),
        ),
        partiesStreamProvider.overrideWith((ref) => Stream.value(const [])),
        dealershipLiquidFundsStreamProvider.overrideWith(
          (ref, filter) => Stream.value((
            accounts: const <AccountBalanceSummaryItem>[],
            summary: DealershipLiquidFundsSummary.empty,
          )),
        ),
        expenseReportStreamProvider.overrideWith(
          (ref, filter) => Stream.value((
            items: const <ExpenseReportItem>[],
            summary: ExpenseReportSummary.empty,
          )),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: const Scaffold(body: ReportsScreen()),
      ),
    );
  }

  group('ReportsScreen Reports Center (CT-067)', () {
    testWidgets('renders all eight report family cards organized in sections', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1440, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(createWidget());
      await tester.pumpAndSettle();

      // Header and guidance
      expect(find.text('Reports & Business Intelligence'), findsOneWidget);
      expect(find.textContaining('Screen 24 (CT-067)'), findsOneWidget);
      expect(
        find.textContaining('zero financial write side effects'),
        findsOneWidget,
      );

      // Section headers
      expect(find.text('Financial Performance'), findsOneWidget);
      expect(find.text('Party & Account Statements'), findsOneWidget);
      expect(find.text('Operations & Logistics'), findsOneWidget);

      // All 8 report card titles from the spec
      expect(find.text('Deal Profitability'), findsOneWidget);
      expect(find.text('Purchase Report'), findsOneWidget);
      expect(find.text('Sales Report'), findsOneWidget);
      expect(find.text('Expense Report'), findsOneWidget);
      expect(find.text('Unified Party Ledger'), findsOneWidget);
      expect(find.text('Bank & Cash Report'), findsOneWidget);
      expect(find.text('Pending-Sale Report'), findsOneWidget);
      expect(find.text('Dispatch & Delivery'), findsOneWidget);

      // Routes with ticket references
      expect(
        find.textContaining('/reports/profitability (CT-071)'),
        findsOneWidget,
      );
      expect(
        find.textContaining('/reports/purchases (CT-068)'),
        findsOneWidget,
      );
      expect(find.textContaining('/reports/sales (CT-069)'), findsOneWidget);
      expect(find.textContaining('/reports/expenses (CT-074)'), findsOneWidget);
      expect(find.textContaining('/reports/parties (CT-072)'), findsOneWidget);
      expect(
        find.textContaining('/reports/bank-cash (CT-073)'),
        findsOneWidget,
      );
      expect(find.textContaining('/reports/pending (CT-070)'), findsOneWidget);
      expect(find.textContaining('/reports/dispatch (CT-075)'), findsOneWidget);

      // Live / Coming Soon badges
      expect(
        find.text('Live'),
        findsNWidgets(8),
      ); // All 8 reports implemented and LIVE!
      expect(find.text('Coming Soon'), findsNothing);
    });

    testWidgets(
      'tapping implemented Deal Profitability card opens report modal',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 1000);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(createWidget());
        await tester.pumpAndSettle();

        // Tap "Deal Profitability" card
        await tester.tap(find.text('Deal Profitability'));
        await tester.pumpAndSettle();

        // Verify profitability report modal opened
        expect(
          find.text('Deal Profitability & Period Income Statement'),
          findsOneWidget,
        );
        expect(find.text('1. Operating Sales Revenue'), findsOneWidget);
        expect(
          find.text('2. Cost of Goods Sold (Landed Attributable Basis)'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'tapping implemented Purchase Report card opens purchase report modal (CT-068)',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 1000);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(createWidget());
        await tester.pumpAndSettle();

        // Tap "Purchase Report" card
        await tester.tap(find.text('Purchase Report'));
        await tester.pumpAndSettle();

        // Verify purchase report screen opened
        expect(find.text('Coal Purchase Report (CT-068)'), findsOneWidget);
      },
    );

    testWidgets(
      'tapping implemented Sales Report card opens sales report modal (CT-069)',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 1000);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(createWidget());
        await tester.pumpAndSettle();

        // Tap "Sales Report" card
        await tester.tap(find.text('Sales Report'));
        await tester.pumpAndSettle();

        // Verify sales report screen opened
        expect(find.text('Coal Sales Report (CT-069)'), findsOneWidget);
      },
    );

    testWidgets(
      'tapping implemented Pending-Sale Report card opens pending sale report modal (CT-070)',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 1200);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(createWidget());
        await tester.pumpAndSettle();

        // Scroll to Pending-Sale Report if needed
        await tester.scrollUntilVisible(
          find.text('Pending-Sale Report'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();

        // Tap "Pending-Sale Report" card
        await tester.tap(find.text('Pending-Sale Report'));
        await tester.pumpAndSettle();

        // Verify pending sale report screen opened
        expect(find.text('Coal Pending-Sale Report (CT-070)'), findsOneWidget);
      },
    );

    testWidgets(
      'tapping implemented Unified Party Ledger card opens party ledger report modal (CT-072)',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 1200);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(createWidget());
        await tester.pumpAndSettle();

        // Scroll to Unified Party Ledger if needed
        await tester.scrollUntilVisible(
          find.text('Unified Party Ledger'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();

        // Tap "Unified Party Ledger" card
        await tester.tap(find.text('Unified Party Ledger'));
        await tester.pumpAndSettle();

        // Verify party ledger report screen opened
        expect(find.text('Unified Party Ledger (CT-072)'), findsOneWidget);
      },
    );

    testWidgets(
      'tapping implemented Bank & Cash Report card opens bank and cash report modal (CT-073)',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 1200);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(createWidget());
        await tester.pumpAndSettle();

        // Scroll to Bank & Cash Report if needed
        await tester.scrollUntilVisible(
          find.text('Bank & Cash Report'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();

        // Tap "Bank & Cash Report" card
        await tester.tap(find.text('Bank & Cash Report'));
        await tester.pumpAndSettle();

        // Verify bank cash report screen opened
        expect(find.text('Bank & Cash Report (CT-073)'), findsOneWidget);
      },
    );

    testWidgets(
      'tapping implemented Expense Report card opens expense report modal (CT-074)',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 1000);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(createWidget());
        await tester.pumpAndSettle();

        // Tap "Expense Report" card
        await tester.tap(find.text('Expense Report'));
        await tester.pumpAndSettle();

        // Verify expense report modal opened
        expect(find.text('Expense Report (CT-074)'), findsOneWidget);
      },
    );

    testWidgets(
      'tapping implemented Dispatch & Delivery card opens report modal',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 1400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(createWidget());
        await tester.pumpAndSettle();

        // Scroll down to find Dispatch & Delivery card
        await tester.scrollUntilVisible(
          find.text('Dispatch & Delivery'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();

        // Tap "Dispatch & Delivery" card
        await tester.tap(find.text('Dispatch & Delivery'));
        await tester.pumpAndSettle();

        // Verify dispatch report screen opened
        expect(
          find.text('Dispatch & Delivery Report (CT-066 / CT-075)'),
          findsOneWidget,
        );
      },
    );
  });
}
