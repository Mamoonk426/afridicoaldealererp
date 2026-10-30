import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/app/theme/app_theme.dart';
import 'package:afridicoaldealererp/core/identity/identifiers.dart';
import 'package:afridicoaldealererp/core/types/business_date.dart';
import 'package:afridicoaldealererp/core/types/pkr_amount.dart';
import 'package:afridicoaldealererp/features/reports/providers/bank_cash_report_providers.dart';
import 'package:afridicoaldealererp/features/reports/ui/bank_cash_report_screen.dart';

class FakeBankCashReportService extends Fake implements BankCashReportService {
  @override
  String generateDetailedCsvReport(
    DetailedAccountStatementReport report, {
    String? dealerName,
  }) {
    return 'CSV_STATEMENT\nAccount,Meezan Current\nClosing,450000';
  }

  @override
  String generateConsolidatedCsvReport({
    required List<AccountBalanceSummaryItem> accounts,
    required DealershipLiquidFundsSummary summary,
    String? dealerName,
  }) {
    return 'CSV_CONSOLIDATED\nTotalFunds,520000';
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final cashAccountId = AccountId('11111111-1111-4111-8111-111111111111');
  final meezanBankAccountId = AccountId('22222222-2222-4222-8222-222222222222');

  final cashSummaryItem = AccountBalanceSummaryItem(
    accountId: cashAccountId,
    accountType: 'CASH',
    accountLabel: 'Cash in Hand',
    isSystemCash: true,
    openingBalance: const PkrAmount.zero(),
    periodInflows: PkrAmount.fromRupees(100000),
    periodOutflows: PkrAmount.fromRupees(30000),
    closingBalance: PkrAmount.fromRupees(70000),
    movementCount: 2,
  );

  final bankSummaryItem = AccountBalanceSummaryItem(
    accountId: meezanBankAccountId,
    accountType: 'BANK',
    accountLabel: 'Meezan Current',
    bankName: 'Meezan Bank Ltd',
    accountNumber: '0102030405',
    isSystemCash: false,
    openingBalance: PkrAmount.fromRupees(700000),
    periodInflows: const PkrAmount.zero(),
    periodOutflows: PkrAmount.fromRupees(250000),
    closingBalance: PkrAmount.fromRupees(450000),
    movementCount: 2,
  );

  final sampleLiquidFundsSummary = DealershipLiquidFundsSummary(
    totalLiquidFunds: PkrAmount.fromRupees(520000),
    totalCashInHand: PkrAmount.fromRupees(70000),
    totalBankBalances: PkrAmount.fromRupees(450000),
    periodTotalInflows: const PkrAmount.zero(),
    periodTotalOutflows: PkrAmount.fromRupees(180000),
    periodNetCashFlow: PkrAmount.fromRupees(-180000),
    periodInternalTransfersTotal: PkrAmount.fromRupees(100000),
    periodOwnerDrawingsTotal: PkrAmount.fromRupees(30000),
    activeAccountsCount: 2,
  );

  final sampleDetailedReport = DetailedAccountStatementReport(
    account: bankSummaryItem,
    fromDate: const BusinessDate(2026, 10, 1),
    toDate: const BusinessDate(2026, 10, 31),
    openingBalance: PkrAmount.fromRupees(700000),
    movements: [
      DetailedAccountMovementItem(
        lineId: 'line-1',
        entryId: 'entry-1',
        operationId: 'op-1',
        accountingDate: '2026-10-05',
        movementType: BankCashMovementType.payment,
        description: 'Cheque to Quetta Mining D-001',
        partyId: PartyId('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb'),
        partyName: 'Quetta Mining Co',
        dealNumber: 'D-001',
        moneyIn: const PkrAmount.zero(),
        moneyOut: PkrAmount.fromRupees(150000),
        netMovement: PkrAmount.fromRupees(-150000),
        runningBalance: PkrAmount.fromRupees(550000),
        createdAt: DateTime(2026, 10, 5),
      ),
      DetailedAccountMovementItem(
        lineId: 'line-2',
        entryId: 'entry-2',
        operationId: 'op-2',
        accountingDate: '2026-10-10',
        movementType: BankCashMovementType.transferOut,
        description: 'ATM Cash Withdrawal to Cash in Hand',
        counterAccountId: cashAccountId,
        counterAccountLabel: 'Cash in Hand',
        dealNumber: null,
        moneyIn: const PkrAmount.zero(),
        moneyOut: PkrAmount.fromRupees(100000),
        netMovement: PkrAmount.fromRupees(-100000),
        runningBalance: PkrAmount.fromRupees(450000),
        createdAt: DateTime(2026, 10, 10),
      ),
    ],
    periodInflows: const PkrAmount.zero(),
    periodOutflows: PkrAmount.fromRupees(250000),
    closingBalance: PkrAmount.fromRupees(450000),
    receiptsTotal: const PkrAmount.zero(),
    paymentsTotal: PkrAmount.fromRupees(150000),
    transfersInTotal: const PkrAmount.zero(),
    transfersOutTotal: PkrAmount.fromRupees(100000),
    expensesTotal: const PkrAmount.zero(),
    drawingsTotal: const PkrAmount.zero(),
  );

  Widget createWidget({AccountId? initialAccountId}) {
    return ProviderScope(
      overrides: [
        bankCashReportServiceProvider.overrideWithValue(
          FakeBankCashReportService(),
        ),
        dealershipLiquidFundsStreamProvider.overrideWith(
          (ref, filter) => Stream.value((
            accounts: [cashSummaryItem, bankSummaryItem],
            summary: sampleLiquidFundsSummary,
          )),
        ),
        detailedAccountStatementStreamProvider.overrideWith(
          (ref, params) => Stream.value(sampleDetailedReport),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: BankCashReportScreen(initialAccountId: initialAccountId),
        ),
      ),
    );
  }

  group('BankCashReportScreen Widget Tests (CT-073)', () {
    testWidgets(
      'renders consolidated view with liquid funds KPI cards and directory table',
      (tester) async {
        tester.view.physicalSize = const Size(1600, 1000);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(createWidget());
        await tester.pumpAndSettle();

        // Title & Guidance
        expect(find.text('Bank & Cash Report (CT-073)'), findsOneWidget);
        expect(
          find.textContaining(
            'Internal transfers move balances between owned accounts',
          ),
          findsOneWidget,
        );

        // KPI summary cards
        expect(find.text('TOTAL LIQUID FUNDS'), findsOneWidget);
        expect(find.text('CASH IN HAND'), findsOneWidget);
        expect(find.text('BANK BALANCES'), findsOneWidget);
        expect(find.text('NET PERIOD CASH FLOW'), findsOneWidget);

        // Segregation audit card
        expect(
          find.text('INTERNAL TRANSFERS (NET 0 DEPLOYMENT)'),
          findsOneWidget,
        );
        expect(find.text('OWNER DRAWINGS (EQUITY REDUCTION)'), findsOneWidget);

        // Accounts directory rows
        expect(find.text('Cash in Hand'), findsWidgets);
        expect(find.text('Meezan Current'), findsWidgets);
      },
    );

    testWidgets(
      'selecting an account switches to detailed statement view and back',
      (tester) async {
        tester.view.physicalSize = const Size(1600, 1000);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(createWidget());
        await tester.pumpAndSettle();

        // Tap on "Statement" button for Meezan Current
        final statementButtons = find.text('Statement');
        expect(statementButtons, findsNWidgets(2));
        await tester.ensureVisible(statementButtons.last);
        await tester.pumpAndSettle();
        await tester.tap(statementButtons.last);
        await tester.pumpAndSettle();

        // Statement view verification
        expect(find.text('Account Statement (CT-073)'), findsOneWidget);
        expect(find.text('Meezan Current'), findsWidgets);
        expect(find.text('Opening Balance'), findsOneWidget);
        expect(find.text('Cheque to Quetta Mining D-001'), findsOneWidget);
        expect(
          find.text('ATM Cash Withdrawal to Cash in Hand'),
          findsOneWidget,
        );

        // Tap "All Accounts Directory" back button
        await tester.tap(find.text('All Accounts Directory'));
        await tester.pumpAndSettle();

        // Returns to consolidated view
        expect(find.text('Bank & Cash Report (CT-073)'), findsOneWidget);
      },
    );

    testWidgets('export consolidated CSV shows confirmation snackbar', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1600, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(createWidget());
      await tester.pumpAndSettle();

      // Find and tap Export CSV button
      final csvButton = find.byTooltip('Export Consolidated CSV (Pure Read)');
      expect(csvButton, findsOneWidget);
      await tester.tap(csvButton);
      await tester.pump();

      // Check snackbar
      expect(
        find.textContaining(
          'Exported consolidated liquid funds summary to CSV',
        ),
        findsOneWidget,
      );
    });
  });
}
