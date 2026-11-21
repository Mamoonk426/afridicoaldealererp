import 'package:afridicoaldealererp/core/accounting/financial_reversal_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'package:afridicoaldealererp/core/accounting/projections_providers.dart';
import 'package:afridicoaldealererp/core/database/app_database.dart'
    hide ExpenseVoucher, ExpenseLine;
import 'package:afridicoaldealererp/core/errors/app_failure.dart';
import 'package:afridicoaldealererp/core/identity/identifiers.dart';
import 'package:afridicoaldealererp/core/types/business_date.dart';
import 'package:afridicoaldealererp/core/types/pkr_amount.dart';
import 'package:afridicoaldealererp/features/bank_cash/models/owned_account.dart';
import 'package:afridicoaldealererp/features/bank_cash/providers/owned_account_providers.dart';
import 'package:afridicoaldealererp/features/expenses/providers/expense_providers.dart';
import 'package:afridicoaldealererp/features/expenses/ui/add_general_expense_screen.dart';
import 'package:afridicoaldealererp/features/expenses/ui/expenses_screen.dart';

class FakeExpenseService extends ExpenseService {
  FakeExpenseService(AppDatabase database) : super(db: database);

  ExpenseVoucherDraft? lastGeneralDraft;
  bool shouldThrowInsufficientFunds = false;

  @override
  Future<ExpenseVoucher> postGeneralExpenseVoucher({
    required ExpenseVoucherDraft draft,
    OperationId? operationId,
  }) async {
    lastGeneralDraft = draft;
    if (shouldThrowInsufficientFunds) {
      throw InsufficientFundsFailure(
        availableFunds: const PkrAmount.zero(),
        requestedAmount: draft.totalAmount,
        message: 'Insufficient funds in paying account for general expenses.',
      );
    }
    return ExpenseVoucher(
      id: 'voucher-gen-123',
      operationId:
          operationId ?? OperationId('00000000-0000-4000-8000-000000000123'),
      dealerId: 'dealer-1',
      accountId: draft.accountId,
      totalAmount: draft.totalAmount,
      expenseDate: draft.expenseDate,
      description: draft.description,
      isReversed: false,
      createdAt: DateTime.now(),
      lines: draft.lines
          .map(
            (l) => ExpenseLine(
              id: 'line-1',
              expenseVoucherId: 'voucher-gen-123',
              category: l.category,
              dealId: null,
              amount: l.amount,
              notes: l.notes,
            ),
          )
          .toList(),
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  final accountId = AccountId('11111111-1111-4111-8111-111111111111');

  final cashAccount = OwnedAccount(
    id: accountId,
    dealerId: 'dealer-1',
    type: OwnedAccountType.cash,
    label: 'Main Office Cash Drawer',
    isSystemCash: true,
    createdAt: DateTime(2026, 1, 1),
  );

  final sampleVoucher = ExpenseVoucher(
    id: 'voucher-1',
    operationId: OperationId('00000000-0000-4000-8000-000000000001'),
    dealerId: 'dealer-1',
    accountId: accountId,
    totalAmount: PkrAmount.fromRupees(50000),
    expenseDate: BusinessDate(2026, 10, 28),
    description: 'Monthly office rent & tea',
    createdAt: DateTime(2026, 10, 28),
    lines: [
      ExpenseLine(
        id: 'line-1',
        expenseVoucherId: 'voucher-1',
        category: ExpenseCategory.officeRent,
        amount: PkrAmount.fromRupees(45000),
        notes: 'October rent',
      ),
      ExpenseLine(
        id: 'line-2',
        expenseVoucherId: 'voucher-1',
        category: ExpenseCategory.teaRefreshment,
        amount: PkrAmount.fromRupees(5000),
        notes: 'Monthly tea',
      ),
    ],
  );

  Widget createWidget({
    required FakeExpenseService fakeService,
    List<ExpenseVoucher> vouchers = const [],
    PkrAmount? availableBalance,
  }) {
    final balance = availableBalance ?? PkrAmount.fromRupees(200000);
    return ProviderScope(
      overrides: [
        reversibleJournalEntriesStreamProvider.overrideWith(
          (ref) => Stream.value([]),
        ),
        expenseServiceProvider.overrideWithValue(fakeService),
        ownedAccountsStreamProvider.overrideWith(
          (ref) => Stream.value([cashAccount]),
        ),
        generalExpensesStreamProvider.overrideWith(
          (ref) => Stream.value(vouchers),
        ),
        accountBalanceProvider(accountId).overrideWith(
          (ref) => Stream.value(
            AccountBalanceProjection(
              accountId: accountId,
              currentBalance: balance,
            ),
          ),
        ),
      ],
      child: const MaterialApp(home: Scaffold(body: ExpensesScreen())),
    );
  }

  testWidgets(
    'ExpensesScreen renders empty state when zero expense vouchers exist',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      final fakeService = FakeExpenseService(AppDatabase());

      await tester.pumpWidget(
        createWidget(fakeService: fakeService, vouchers: []),
      );
      await tester.pumpAndSettle();

      expect(find.text('Expenses & Drawings'), findsOneWidget);
      expect(find.text('Record Expense'), findsOneWidget);
      expect(find.text('Owner Drawing'), findsOneWidget);
      expect(find.text('No expense vouchers recorded'), findsOneWidget);
      expect(find.text('Record First Expense'), findsOneWidget);
    },
  );

  testWidgets(
    'ExpensesScreen renders summary cards and itemized vouchers list when vouchers exist',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      final fakeService = FakeExpenseService(AppDatabase());

      await tester.pumpWidget(
        createWidget(fakeService: fakeService, vouchers: [sampleVoucher]),
      );
      await tester.pumpAndSettle();

      expect(find.text('Total General Expenses'), findsOneWidget);
      expect(find.text('Overhead Vouchers'), findsOneWidget);
      expect(find.text('Available Accounts'), findsOneWidget);

      expect(find.text('Monthly office rent & tea'), findsOneWidget);
      expect(find.text('PAID'), findsOneWidget);
      expect(find.text('Office Rent'), findsOneWidget);
      expect(find.text('Tea & Refreshments'), findsOneWidget);
    },
  );

  testWidgets(
    'AddGeneralExpenseScreen records itemized general expense voucher',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      final fakeService = FakeExpenseService(AppDatabase());

      await tester.pumpWidget(
        createWidget(fakeService: fakeService, vouchers: []),
      );
      await tester.pumpAndSettle();

      // Tap "Record Expense" to open dialog
      await tester.tap(find.widgetWithText(ElevatedButton, 'Record Expense'));
      await tester.pumpAndSettle();

      expect(find.byType(AddGeneralExpenseScreen), findsOneWidget);
      expect(find.text('Record General Expense'), findsOneWidget);

      // Select paying account
      await tester.tap(find.byType(DropdownButtonFormField<AccountId>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Main Office Cash Drawer (Cash)').last);
      await tester.pumpAndSettle();

      // Enter line amount
      await tester.enterText(
        find.widgetWithText(TextFormField, '0').first,
        '35000',
      );
      await tester.pumpAndSettle();

      // Verify dynamic total
      expect(find.text('Rs 35,000.00'), findsOneWidget);

      // Tap "Post General Expense"
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Post General Expense'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Post General Expense'));
      await tester.pumpAndSettle();

      // Dialog should close and service should be called
      expect(find.byType(AddGeneralExpenseScreen), findsNothing);
      expect(fakeService.lastGeneralDraft, isNotNull);
      expect(
        fakeService.lastGeneralDraft!.totalAmount,
        PkrAmount.fromRupees(35000),
      );
      expect(fakeService.lastGeneralDraft!.accountId, accountId);
      expect(fakeService.lastGeneralDraft!.lines.length, 1);
    },
  );

  testWidgets(
    'AddGeneralExpenseScreen shows error banner when insufficient funds',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      final fakeService = FakeExpenseService(AppDatabase());
      fakeService.shouldThrowInsufficientFunds = true;

      await tester.pumpWidget(
        createWidget(fakeService: fakeService, vouchers: []),
      );
      await tester.pumpAndSettle();

      // Tap "Record Expense"
      await tester.tap(find.widgetWithText(ElevatedButton, 'Record Expense'));
      await tester.pumpAndSettle();

      // Select account
      await tester.tap(find.byType(DropdownButtonFormField<AccountId>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Main Office Cash Drawer (Cash)').last);
      await tester.pumpAndSettle();

      // Enter amount
      await tester.enterText(
        find.widgetWithText(TextFormField, '0').first,
        '500000',
      );
      await tester.pumpAndSettle();

      // Post
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Post General Expense'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Post General Expense'));
      await tester.pumpAndSettle();

      // Error banner should be visible
      expect(find.byIcon(LucideIcons.alertCircle), findsOneWidget);
      expect(
        find.text('Insufficient funds in paying account for general expenses.'),
        findsOneWidget,
      );
      expect(find.byType(AddGeneralExpenseScreen), findsOneWidget);
    },
  );
}
