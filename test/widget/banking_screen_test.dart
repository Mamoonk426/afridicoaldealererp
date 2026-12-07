import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/app/theme/app_theme.dart';
import 'package:afridicoaldealererp/core/accounting/projections_providers.dart';
import 'package:afridicoaldealererp/core/identity/identifiers.dart';
import 'package:afridicoaldealererp/core/types/pkr_amount.dart';
import 'package:afridicoaldealererp/core/widgets/erp_components.dart';
import 'package:afridicoaldealererp/features/bank_cash/models/owned_account.dart';
import 'package:afridicoaldealererp/features/bank_cash/providers/owned_account_providers.dart';
import 'package:afridicoaldealererp/features/banking/ui/banking_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final cashAccount = OwnedAccount(
    id: AccountId('11111111-1111-4111-8111-111111111111'),
    dealerId: 'dealer-1',
    type: OwnedAccountType.cash,
    label: 'Cash in Hand',
    isSystemCash: true,
    createdAt: DateTime.now(),
  );

  final bankAccount = OwnedAccount(
    id: AccountId('22222222-2222-4222-8222-222222222222'),
    dealerId: 'dealer-1',
    type: OwnedAccountType.bank,
    label: 'Meezan Corporate',
    bankName: 'Meezan Bank Ltd',
    accountNumber: '0101010101',
    iban: 'PK81MEZN0000000101010101',
    isSystemCash: false,
    createdAt: DateTime.now(),
  );

  Widget createWidget({List<OwnedAccount>? accounts}) {
    final list = accounts ?? [cashAccount, bankAccount];

    return ProviderScope(
      overrides: [
        ownedAccountsStreamProvider.overrideWith((ref) => Stream.value(list)),
        accountBalanceProvider(cashAccount.id).overrideWith(
          (ref) => Stream.value(
            AccountBalanceProjection(
              accountId: cashAccount.id,
              currentBalance: PkrAmount.fromRupees(250000), // PKR 250,000.00
            ),
          ),
        ),
        accountBalanceProvider(bankAccount.id).overrideWith(
          (ref) => Stream.value(
            AccountBalanceProjection(
              accountId: bankAccount.id,
              currentBalance: PkrAmount.fromRupees(5000000), // PKR 5,000,000.00
            ),
          ),
        ),
        accountStatementStreamProvider.overrideWith(
          (ref, filter) => Stream.value(
            AccountStatement(
              accountId: filter.accountId,
              entries: const [],
              openingBalance: const PkrAmount.zero(),
              totalDebits: const PkrAmount.zero(),
              totalCredits: const PkrAmount.zero(),
              closingBalance: const PkrAmount.zero(),
            ),
          ),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: const Scaffold(body: BankingScreen()),
      ),
    );
  }

  group('BankingScreen Widget Tests (CT-026, CT-027, CT-028)', () {
    testWidgets(
      'renders Cash in Hand and Bank accounts with projected balances',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(createWidget());
        await tester.pumpAndSettle();

        expect(find.text('Bank & Cash Accounts'), findsOneWidget);
        expect(find.text('Set Up Cash in Hand'), findsNothing);
        expect(find.text('Add Bank Account'), findsOneWidget);

        // Verify accounts and labels
        expect(find.text('Cash in Hand'), findsNWidgets(2));
        expect(find.text('Meezan Corporate'), findsOneWidget);

        // Verify projected balances from projection service (pure read)
        expect(find.textContaining('Rs 250,000.00'), findsWidgets);
        expect(find.textContaining('Rs 5,000,000.00'), findsWidgets);

        // Verify table attribute headers and absence of Required System Account label
        expect(find.text('ACCOUNT'), findsOneWidget);
        expect(find.text('TYPE'), findsOneWidget);
        expect(find.text('BANK & BRANCH'), findsOneWidget);
        expect(find.text('ACCOUNT # / IBAN'), findsOneWidget);
        expect(find.text('PROJECTED BALANCE'), findsOneWidget);
        expect(find.text('ACTIONS'), findsOneWidget);
        expect(find.text('Required System Account'), findsNothing);
      },
    );

    testWidgets('clicking Add Bank Account opens entry dialog', (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(createWidget());
      await tester.pumpAndSettle();

      await tester.tap(find.text('Add Bank Account'));
      await tester.pumpAndSettle();

      expect(
        find.text('Add Bank Account'),
        findsOneWidget,
      ); // The account form is a page; the bank directory is offstage.
      expect(find.text('Account label'), findsNWidgets(2));
      expect(find.text('Bank name'), findsNWidgets(2));
      expect(find.text('Account number'), findsNWidgets(2));
      expect(find.text('IBAN'), findsNWidgets(2));
    });

    testWidgets('invalid IBAN stays on form and shows error', (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(createWidget());
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add Bank Account'));
      await tester.pumpAndSettle();

      final fields = find.byType(TextField);
      expect(fields, findsNWidgets(5));
      await tester.enterText(fields.at(0), 'Company Business Account');
      await tester.enterText(fields.at(1), 'Standard Chartered Bank');
      await tester.enterText(fields.at(2), '1123456702');
      await tester.enterText(fields.at(3), 'PK37SCBL0000001123456702');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      expect(find.text('Add Bank Account'), findsOneWidget);
      expect(find.textContaining('Invalid IBAN check digits'), findsOneWidget);
      expect(find.text('Company Business Account'), findsWidgets);
    });

    testWidgets('clicking Transfer Funds opens TransferFundsScreen (CT-050)', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(createWidget());
      await tester.pumpAndSettle();

      expect(find.text('Transfer Funds'), findsOneWidget);
      await tester.tap(find.text('Transfer Funds'));
      await tester.pumpAndSettle();

      expect(find.text('Transfer Funds Between Accounts'), findsOneWidget);
      expect(find.text('Source Account (Transfer Out) *'), findsOneWidget);
      expect(find.text('Destination Account (Transfer In) *'), findsOneWidget);
      expect(find.text('Transfer Amount (PKR) *'), findsOneWidget);
      expect(find.text('Confirm Transfer'), findsOneWidget);
    });

    testWidgets('clicking Owner Drawing opens OwnerDrawingScreen (CT-053)', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(createWidget());
      await tester.pumpAndSettle();

      expect(find.text('Owner Drawing'), findsOneWidget);
      await tester.tap(find.text('Owner Drawing'));
      await tester.pumpAndSettle();

      expect(find.text('Owner Personal Drawing'), findsOneWidget);
      expect(find.text('Paying Bank or Cash Account *'), findsOneWidget);
      expect(find.text('Withdrawal Amount (PKR) *'), findsOneWidget);
      expect(find.text('Record Drawing'), findsOneWidget);
    });

    testWidgets(
      'clicking Statement button opens AccountStatementScreen (CT-058 / Screen 18)',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(createWidget());
        await tester.pumpAndSettle();

        final statementButtons = find.text('Statement');
        expect(statementButtons, findsWidgets);

        // Tap the first statement button (for Cash in Hand)
        await tester.tap(statementButtons.first);
        await tester.pumpAndSettle();

        expect(find.text('Cash in Hand'), findsWidgets);
        expect(find.text('All Time'), findsOneWidget);
        expect(find.text('Opening Balance'), findsOneWidget);
        expect(find.text('Closing Balance'), findsOneWidget);
      },
    );

    testWidgets('renders expandable data cards on mobile width (< 600px)', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(createWidget());
      await tester.pumpAndSettle();

      // Verify KPI metrics grid is 2 per row on mobile width
      final cardFinders = find.descendant(
        of: find.byType(ErpMetricGrid),
        matching: find.byType(SizedBox),
      );
      final firstCardWidth = tester.getSize(cardFinders.first).width;
      // 390 - 48 = 342. (342 - 10) / 2 = 166px.
      expect(firstCardWidth, closeTo(166, 1.0));

      // Check mobile account card exists
      final bankCard = find.byKey(
        ValueKey('account_card_${bankAccount.id.value}'),
      );
      expect(bankCard, findsOneWidget);

      // Before expansion, detailed fields like IBAN and Statement button in card are not expanded
      expect(
        find.byKey(ValueKey('account_statement_btn_${bankAccount.id.value}')),
        findsNothing,
      );

      // Tap to expand
      await tester.ensureVisible(bankCard);
      await tester.pumpAndSettle();
      await tester.tap(bankCard);
      await tester.pumpAndSettle();

      // Now details are visible
      expect(find.text('Account Number'), findsOneWidget);
      expect(find.text('0101010101'), findsOneWidget);
      expect(
        find.byKey(ValueKey('account_statement_btn_${bankAccount.id.value}')),
        findsOneWidget,
      );
    });
  });
}
