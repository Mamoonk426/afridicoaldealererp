import 'package:afridicoaldealererp/core/accounting/financial_reversal_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/app/theme/app_theme.dart';
import 'package:afridicoaldealererp/core/accounting/projections_providers.dart';
import 'package:afridicoaldealererp/core/identity/identifiers.dart';
import 'package:afridicoaldealererp/core/types/business_date.dart';
import 'package:afridicoaldealererp/core/types/pkr_amount.dart';
import 'package:afridicoaldealererp/features/bank_cash/models/owned_account.dart';
import 'package:afridicoaldealererp/features/bank_cash/ui/account_statement_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final testAccount = OwnedAccount(
    id: AccountId('22222222-2222-4222-8222-222222222222'),
    dealerId: 'dealer-1',
    type: OwnedAccountType.bank,
    label: 'Meezan Bank - Main Operations',
    bankName: 'Meezan Bank Ltd',
    accountNumber: '0101-01020304',
    iban: 'PK81MEZN0001010102030401',
    isSystemCash: false,
    createdAt: DateTime(2026, 1, 1),
  );

  Widget createWidget({required AccountStatement statement}) {
    return ProviderScope(
      overrides: [
        reversibleJournalEntriesStreamProvider.overrideWith(
          (ref) => Stream.value([]),
        ),
        accountStatementStreamProvider.overrideWith(
          (ref, filter) => Stream.value(statement),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: Center(child: AccountStatementScreen(account: testAccount)),
        ),
      ),
    );
  }

  group('AccountStatementScreen Widget Tests (CT-058 / Screen 18)', () {
    testWidgets(
      'renders account details and empty state message when no movements',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final emptyStatement = AccountStatement(
          accountId: testAccount.id,
          entries: const [],
          openingBalance: const PkrAmount.zero(),
          totalDebits: const PkrAmount.zero(),
          totalCredits: const PkrAmount.zero(),
          closingBalance: const PkrAmount.zero(),
        );

        await tester.pumpWidget(createWidget(statement: emptyStatement));
        await tester.pumpAndSettle();

        // Verify Header
        expect(find.text('Meezan Bank - Main Operations'), findsOneWidget);
        expect(find.text('Bank Account'), findsOneWidget);
        expect(find.textContaining('0101-01020304'), findsOneWidget);

        // Verify Filter Chips
        expect(find.text('All Time'), findsOneWidget);
        expect(find.text('This Month'), findsOneWidget);
        expect(find.text('Last 30 Days'), findsOneWidget);
        expect(find.text('Custom Range'), findsOneWidget);

        // Verify Empty State
        expect(
          find.text(
            'No posted money movements found for this account in the selected period.',
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'renders summary KPI boxes and transaction ledger rows accurately',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final statement = AccountStatement(
          accountId: testAccount.id,
          openingBalance: PkrAmount.fromRupees(100000), // Rs 100,000.00
          totalDebits: PkrAmount.fromRupees(500000), // Rs 500,000.00
          totalCredits: PkrAmount.fromRupees(200000), // Rs 200,000.00
          closingBalance: PkrAmount.fromRupees(400000), // Rs 400,000.00
          fromDate: const BusinessDate(2026, 10, 1),
          toDate: const BusinessDate(2026, 10, 31),
          entries: [
            AccountStatementEntry(
              lineId: 'line-1',
              entryId: 'entry-1',
              operationId: 'op-1',
              accountingDate: '2026-10-05',
              entryMemo: 'Payment from Lucky Cement',
              lineMemo: 'Receipt into Meezan Bank',
              partyId: PartyId('33333333-3333-4333-8333-333333333333'),
              partyName: 'Lucky Cement Industries',
              debit: PkrAmount.fromRupees(500000),
              credit: const PkrAmount.zero(),
              netMovement: PkrAmount.fromRupees(500000),
              runningBalance: PkrAmount.fromRupees(600000),
              createdAt: DateTime(2026, 10, 5),
            ),
            AccountStatementEntry(
              lineId: 'line-2',
              entryId: 'entry-2',
              operationId: 'op-2',
              accountingDate: '2026-10-12',
              entryMemo: 'Transfer to Cash in Hand',
              lineMemo: 'Transfer source',
              counterAccountId: AccountId(
                '11111111-1111-4111-8111-111111111111',
              ),
              counterAccountLabel: 'Cash in Hand',
              debit: const PkrAmount.zero(),
              credit: PkrAmount.fromRupees(200000),
              netMovement: PkrAmount.fromRupees(-200000),
              runningBalance: PkrAmount.fromRupees(400000),
              createdAt: DateTime(2026, 10, 12),
            ),
          ],
        );

        await tester.pumpWidget(createWidget(statement: statement));
        await tester.pumpAndSettle();

        // Summary KPIs
        expect(find.text('Opening Balance'), findsOneWidget);
        expect(find.text('Money In (+)'), findsWidgets);
        expect(find.text('Money Out (-)'), findsWidgets);
        expect(find.text('Closing Balance'), findsOneWidget);

        // Ledger Transactions Rows
        expect(
          tester
              .getSize(find.byKey(const ValueKey('account_statement_ledger')))
              .height,
          greaterThan(500),
        );
        expect(find.text('Payment from Lucky Cement'), findsOneWidget);
        expect(find.text('Lucky Cement Industries'), findsOneWidget);
        expect(find.text('Transfer to Cash in Hand'), findsOneWidget);
        expect(find.text('Account: Cash in Hand'), findsOneWidget);
        expect(
          tester.getTopLeft(find.text('Transfer to Cash in Hand')).dy,
          lessThan(
            tester.getTopLeft(find.text('Payment from Lucky Cement')).dy,
          ),
        );

        // Running Balances in Table
        expect(find.text('Rs 600,000.00'), findsOneWidget);
        expect(
          find.text('Rs 400,000.00'),
          findsWidgets,
        ); // Summary Closing and Row 2 Running Balance
      },
    );

    testWidgets(
      'renders expandable transaction cards without layout errors on mobile screens',
      (tester) async {
        tester.view.physicalSize = const Size(390 * 3, 844 * 3);
        tester.view.devicePixelRatio = 3.0;
        addTearDown(tester.view.resetPhysicalSize);

        final statement = AccountStatement(
          accountId: testAccount.id,
          openingBalance: PkrAmount.fromRupees(100000),
          totalDebits: PkrAmount.fromRupees(500000),
          totalCredits: PkrAmount.fromRupees(200000),
          closingBalance: PkrAmount.fromRupees(400000),
          fromDate: const BusinessDate(2026, 10, 1),
          toDate: const BusinessDate(2026, 10, 31),
          entries: [
            AccountStatementEntry(
              lineId: 'line-1',
              entryId: 'entry-1',
              operationId: 'op-1',
              accountingDate: '2026-10-05',
              entryMemo: 'Payment from Lucky Cement',
              lineMemo: 'Receipt into Meezan Bank',
              partyId: PartyId('33333333-3333-4333-8333-333333333333'),
              partyName: 'Lucky Cement Industries',
              debit: PkrAmount.fromRupees(500000),
              credit: const PkrAmount.zero(),
              netMovement: PkrAmount.fromRupees(500000),
              runningBalance: PkrAmount.fromRupees(600000),
              createdAt: DateTime(2026, 10, 5),
            ),
            AccountStatementEntry(
              lineId: 'line-2',
              entryId: 'entry-2',
              operationId: 'op-2',
              accountingDate: '2026-10-12',
              entryMemo: 'Transfer to Cash in Hand',
              lineMemo: 'Transfer source',
              counterAccountId: AccountId(
                '11111111-1111-4111-8111-111111111111',
              ),
              counterAccountLabel: 'Cash in Hand',
              debit: const PkrAmount.zero(),
              credit: PkrAmount.fromRupees(200000),
              netMovement: PkrAmount.fromRupees(-200000),
              runningBalance: PkrAmount.fromRupees(400000),
              createdAt: DateTime(2026, 10, 12),
            ),
          ],
        );

        await tester.pumpWidget(createWidget(statement: statement));
        await tester.pumpAndSettle();

        // Check that mobile ledger container is rendered
        expect(
          find.byKey(const ValueKey('account_statement_ledger')),
          findsOneWidget,
        );

        // Verify transaction cards exist and render labels properly
        expect(find.text('Payment from Lucky Cement'), findsOneWidget);
        expect(find.text('Transfer to Cash in Hand'), findsOneWidget);
        expect(find.text('+Rs 500,000.00'), findsOneWidget);
        expect(find.text('-Rs 200,000.00'), findsOneWidget);

        // Verify full-width action buttons for Transfer and Owner Drawing
        final transferFinder = find.widgetWithText(OutlinedButton, 'Transfer');
        final drawingFinder = find.widgetWithText(
          OutlinedButton,
          'Owner Drawing',
        );
        expect(transferFinder, findsOneWidget);
        expect(drawingFinder, findsOneWidget);

        final transferWidth = tester.getSize(transferFinder).width;
        final drawingWidth = tester.getSize(drawingFinder).width;
        expect(transferWidth, closeTo(drawingWidth, 1.0));
        // Available width: 390 - (24 * 2) = 342. Two buttons with 10px gap: 166px each.
        expect(transferWidth + drawingWidth + 10, closeTo(342, 1.0));
      },
    );

    testWidgets('long transaction history scrolls through the full page', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final statement = AccountStatement(
        accountId: testAccount.id,
        openingBalance: const PkrAmount.zero(),
        totalDebits: PkrAmount.fromRupees(30),
        totalCredits: const PkrAmount.zero(),
        closingBalance: PkrAmount.fromRupees(30),
        entries: List.generate(
          30,
          (index) => AccountStatementEntry(
            lineId: 'line-$index',
            entryId: 'entry-$index',
            operationId: 'op-$index',
            accountingDate: '2026-10-30',
            entryMemo: 'Transaction $index',
            debit: PkrAmount.fromRupees(1),
            credit: const PkrAmount.zero(),
            netMovement: PkrAmount.fromRupees(1),
            runningBalance: PkrAmount.fromRupees(index + 1),
            createdAt: DateTime(2026, 10, 30),
          ),
        ),
      );

      await tester.pumpWidget(createWidget(statement: statement));
      await tester.pumpAndSettle();
      final pageScroll = tester.state<ScrollableState>(
        find
            .descendant(
              of: find.byType(CustomScrollView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(pageScroll.position.maxScrollExtent, greaterThan(0));
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -500));
      await tester.pumpAndSettle();
      expect(pageScroll.position.pixels, greaterThan(0));
    });

    testWidgets('allows tapping preset chips to change filter period', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final statement = AccountStatement(
        accountId: testAccount.id,
        entries: const [],
        openingBalance: const PkrAmount.zero(),
        totalDebits: const PkrAmount.zero(),
        totalCredits: const PkrAmount.zero(),
        closingBalance: const PkrAmount.zero(),
      );

      await tester.pumpWidget(createWidget(statement: statement));
      await tester.pumpAndSettle();

      // Tap "This Month"
      await tester.tap(find.text('This Month'));
      await tester.pumpAndSettle();

      // Verify date range text indicator appears
      expect(find.textContaining('Range:'), findsOneWidget);

      // Tap "Last 30 Days"
      await tester.tap(find.text('Last 30 Days'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Range:'), findsOneWidget);

      // Tap "All Time"
      await tester.tap(find.text('All Time'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Range:'), findsNothing);
    });
  });
}
