import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/app/theme/app_theme.dart';
import 'package:afridicoaldealererp/core/identity/identifiers.dart';
import 'package:afridicoaldealererp/core/types/business_date.dart';
import 'package:afridicoaldealererp/core/types/pkr_amount.dart';
import 'package:afridicoaldealererp/features/reports/providers/expense_report_providers.dart';
import 'package:afridicoaldealererp/features/reports/ui/expense_report_screen.dart';

class FakeExpenseReportService extends Fake implements ExpenseReportService {
  @override
  String generateCsvReport({
    required List<ExpenseReportItem> items,
    required ExpenseReportSummary summary,
    String? dealerName,
  }) {
    return 'CSV_HEADER\nTotal,135000\nDirect,70000\nGeneral,65000';
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final item1 = ExpenseReportItem(
    lineId: 'el-1',
    voucherId: 'ev-1',
    operationId: 'op-1',
    expenseDate: const BusinessDate(2026, 10, 5),
    isDirect: true,
    dealId: DealId('22222222-2222-4222-8222-222222222222'),
    dealNumber: 'D-001',
    category: ExpenseCategory.freight,
    categoryDisplayName: 'Freight / Transport',
    amount: PkrAmount.fromRupees(40000),
    payingAccountId: AccountId('11111111-1111-4111-8111-111111111111'),
    payingAccountLabel: 'Meezan Current',
    notes: 'Freight from Degari mine to yard',
    voucherDescription: 'Coal Freight D-001',
    isCapitalizedInventory: false,
    isRecognizedCogs: true,
    isOperatingOverhead: false,
    createdAt: DateTime(2026, 10, 5),
  );

  final item2 = ExpenseReportItem(
    lineId: 'el-4',
    voucherId: 'ev-3',
    operationId: 'op-3',
    expenseDate: const BusinessDate(2026, 10, 12),
    isDirect: false,
    dealId: null,
    dealNumber: null,
    category: ExpenseCategory.officeRent,
    categoryDisplayName: 'Office Rent',
    amount: PkrAmount.fromRupees(50000),
    payingAccountId: AccountId('11111111-1111-4111-8111-111111111111'),
    payingAccountLabel: 'Meezan Current',
    notes: 'Monthly yard lease',
    voucherDescription: 'October Yard Overhead',
    isCapitalizedInventory: false,
    isRecognizedCogs: false,
    isOperatingOverhead: true,
    createdAt: DateTime(2026, 10, 12),
  );

  final sampleSummary = ExpenseReportSummary(
    totalExpenses: PkrAmount.fromRupees(90000),
    totalDirectExpenses: PkrAmount.fromRupees(40000),
    totalGeneralExpenses: PkrAmount.fromRupees(50000),
    directExpensesRatio: 44.4,
    generalExpensesRatio: 55.6,
    capitalizedInventoryDirectTotal: const PkrAmount.zero(),
    recognizedCogsDirectTotal: PkrAmount.fromRupees(40000),
    ownerDrawingsExcludedTotal: PkrAmount.fromRupees(35000),
    totalLineCount: 2,
    totalVouchersCount: 2,
    categoryBreakdowns: [
      ExpenseCategoryBreakdown(
        category: ExpenseCategory.officeRent,
        categoryDisplayName: 'Office Rent',
        isDirect: false,
        totalAmount: PkrAmount.fromRupees(50000),
        itemCount: 1,
        percentageOfTotal: 55.6,
      ),
      ExpenseCategoryBreakdown(
        category: ExpenseCategory.freight,
        categoryDisplayName: 'Freight / Transport',
        isDirect: true,
        totalAmount: PkrAmount.fromRupees(40000),
        itemCount: 1,
        percentageOfTotal: 44.4,
      ),
    ],
  );

  Widget createWidget() {
    return ProviderScope(
      overrides: [
        expenseReportServiceProvider.overrideWithValue(
          FakeExpenseReportService(),
        ),
        expenseReportStreamProvider.overrideWith(
          (ref, filter) =>
              Stream.value((items: [item1, item2], summary: sampleSummary)),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: const Scaffold(body: ExpenseReportScreen()),
      ),
    );
  }

  group('ExpenseReportScreen Widget Tests (CT-074)', () {
    testWidgets(
      'renders screen header, guidance banner, KPI cards, and itemized table',
      (tester) async {
        tester.view.physicalSize = const Size(1600, 1000);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(createWidget());
        await tester.pumpAndSettle();

        // Title & Guidance
        expect(find.text('Expense Report'), findsOneWidget);
        expect(
          find.textContaining('Direct costs remain in inventory until sale'),
          findsOneWidget,
        );
        expect(
          find.textContaining('Owner personal drawings are strictly excluded'),
          findsOneWidget,
        );

        // KPI summary cards
        expect(find.text('TOTAL OPERATIONAL EXPENSES'), findsOneWidget);
        expect(find.text('DIRECT LANDED COSTS'), findsOneWidget);
        expect(find.text('GENERAL OVERHEAD'), findsOneWidget);
        expect(find.text('EXCLUDED OWNER DRAWINGS'), findsOneWidget);

        // Category distribution section
        expect(find.text('Category Distribution & Allocation'), findsOneWidget);
        expect(find.text('Office Rent'), findsWidgets);
        expect(find.text('Freight / Transport'), findsWidgets);

        // Itemized table rows
        expect(find.text('D-001'), findsWidgets);
        expect(find.text('Meezan Current'), findsWidgets);
      },
    );

    testWidgets('filtering by type chips toggles selection', (tester) async {
      tester.view.physicalSize = const Size(1600, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(createWidget());
      await tester.pumpAndSettle();

      // Tap on "Direct Landed (Deals)" filter chip
      await tester.tap(find.text('Direct Landed (Deals)'));
      await tester.pumpAndSettle();

      // Tap on "General Overhead" filter chip
      await tester.tap(find.text('General Overhead'));
      await tester.pumpAndSettle();

      expect(find.text('Expense Report'), findsOneWidget);
    });

    testWidgets('export CSV button shows snackbar confirmation', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1600, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(createWidget());
      await tester.pumpAndSettle();

      // Find and tap Export CSV button
      final csvButton = find.byTooltip('Export CSV (Pure Read)');
      expect(csvButton, findsOneWidget);
      await tester.tap(csvButton);
      await tester.pump();

      // Check snackbar
      expect(
        find.textContaining('Exported 2 itemized expenses to CSV'),
        findsOneWidget,
      );
    });

    testWidgets(
      'renders ExpandableDataCard on mobile viewport and expands details',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(createWidget());
        await tester.pumpAndSettle();

        // DataTable should not be present on mobile
        expect(find.byType(DataTable), findsNothing);

        // Scroll down until the card is visible in the scrollable view
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('expense_card_el-1')),
          300,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();

        // ExpandableDataCards should be rendered
        expect(find.byKey(const ValueKey('expense_card_el-1')), findsOneWidget);

        // Initially collapsed: tap card to expand
        await tester.tap(find.byKey(const ValueKey('expense_card_el-1')));
        await tester.pumpAndSettle();

        // Expanded details visible
        expect(find.text('Direct (Deal Landed Cost)'), findsOneWidget);
        expect(find.text('Recognized in COGS'), findsOneWidget);
        expect(find.byKey(const ValueKey('view_deal_el-1')), findsOneWidget);
      },
    );
  });
}
