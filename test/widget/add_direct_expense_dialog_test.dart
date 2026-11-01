import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'package:afridicoaldealererp/app/theme/app_theme.dart';
import 'package:afridicoaldealererp/core/accounting/projections_providers.dart';
import 'package:afridicoaldealererp/core/database/app_database.dart'
    hide ExpenseVoucher, ExpenseLine;
import 'package:afridicoaldealererp/core/errors/app_failure.dart';
import 'package:afridicoaldealererp/core/identity/identifiers.dart';
import 'package:afridicoaldealererp/core/types/pkr_amount.dart';
import 'package:afridicoaldealererp/features/bank_cash/models/owned_account.dart';
import 'package:afridicoaldealererp/features/bank_cash/providers/owned_account_providers.dart';
import 'package:afridicoaldealererp/features/expenses/providers/expense_providers.dart';
import 'package:afridicoaldealererp/features/expenses/ui/add_direct_expense_screen.dart';

class FakeExpenseService extends ExpenseService {
  FakeExpenseService(AppDatabase database) : super(db: database);

  ExpenseVoucherDraft? lastDraft;
  DealId? lastDealId;
  bool shouldThrowInsufficientFunds = false;

  @override
  Future<ExpenseVoucher> postDirectExpenseVoucher({
    required ExpenseVoucherDraft draft,
    required DealId dealId,
    OperationId? operationId,
    String customEventType = 'DIRECT_EXPENSE_POSTED',
    Map<String, dynamic>? extraPayload,
  }) async {
    lastDraft = draft;
    lastDealId = dealId;
    if (shouldThrowInsufficientFunds) {
      throw InsufficientFundsFailure(
        availableFunds: const PkrAmount.zero(),
        requestedAmount: draft.totalAmount,
        message: 'Insufficient funds in paying account for direct expenses.',
      );
    }
    return ExpenseVoucher(
      id: 'voucher-123',
      operationId: operationId ?? OperationId('op-123'),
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
              expenseVoucherId: 'voucher-123',
              category: l.category,
              dealId: dealId,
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

  final accountId = AccountId('11111111-1111-4111-8111-111111111111');
  final dealId = DealId('22222222-2222-4222-8222-222222222222');

  final bankAccount = OwnedAccount(
    id: accountId,
    dealerId: 'dealer-1',
    type: OwnedAccountType.bank,
    label: 'Meezan Bank Operations',
    bankName: 'Meezan Bank',
    accountNumber: '0101-01020304',
    isSystemCash: false,
    createdAt: DateTime.now(),
  );

  Widget createWidget({
    required FakeExpenseService fakeService,
    required AppDatabase database,
    AccountId? preselectedAccount,
  }) {
    return ProviderScope(
      overrides: [
        expenseServiceProvider.overrideWithValue(fakeService),
        ownedAccountsStreamProvider.overrideWith(
          (ref) => Stream.value([bankAccount]),
        ),
        accountBalanceProvider(accountId).overrideWith(
          (ref) => Stream.value(
            AccountBalanceProjection(
              accountId: accountId,
              currentBalance: PkrAmount.fromRupees(800000), // Rs 800,000
            ),
          ),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: AddDirectExpenseScreen(
            dealId: dealId,
            dealNumber: 'D-DSK-000051',
            preselectedAccountId: preselectedAccount,
          ),
        ),
      ),
    );
  }

  group('AddDirectExpenseScreen Widget Tests (CT-051)', () {
    testWidgets(
      'renders all fields, allows adding lines, and calculates dynamic total',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final db = AppDatabase.forTesting(NativeDatabase.memory());
        addTearDown(db.close);
        final fake = FakeExpenseService(db);

        await tester.pumpWidget(
          createWidget(
            fakeService: fake,
            database: db,
            preselectedAccount: accountId,
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.text('Add Direct Landed Cost (D-DSK-000051)'),
          findsOneWidget,
        );
        expect(find.text('Paying Bank or Cash Account *'), findsOneWidget);
        expect(find.text('Itemized Cost Lines'), findsOneWidget);
        expect(find.text('Add Another Cost'), findsOneWidget);
        expect(find.text('Freight / Transport'), findsOneWidget);

        // Enter 120,000 in line 1
        final amountFields = find.widgetWithText(
          TextFormField,
          'Amount (PKR) *',
        );
        expect(amountFields, findsOneWidget);
        await tester.enterText(amountFields.first, '120000');
        await tester.pumpAndSettle();

        expect(find.text('Rs 120,000.00'), findsOneWidget);

        // Tap Add Another Cost
        await tester.tap(find.text('Add Another Cost'));
        await tester.pumpAndSettle();

        expect(
          find.widgetWithText(TextFormField, 'Amount (PKR) *'),
          findsNWidgets(2),
        );
        expect(
          find.byIcon(LucideIcons.trash2),
          findsNWidgets(2),
        ); // Both lines show trash icon

        // Enter 30,000 in line 2
        final secondAmount = find
            .widgetWithText(TextFormField, 'Amount (PKR) *')
            .at(1);
        await tester.enterText(secondAmount, '30000');
        await tester.pumpAndSettle();

        // Total becomes 150,000
        expect(find.text('Rs 150,000.00'), findsOneWidget);
      },
    );

    testWidgets(
      'submitting itemized direct expense calls service and closes dialog',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final db = AppDatabase.forTesting(NativeDatabase.memory());
        addTearDown(db.close);
        final fake = FakeExpenseService(db);

        await tester.pumpWidget(
          createWidget(
            fakeService: fake,
            database: db,
            preselectedAccount: accountId,
          ),
        );
        await tester.pumpAndSettle();

        final amountField = find.widgetWithText(
          TextFormField,
          'Amount (PKR) *',
        );
        await tester.enterText(amountField, '75000');
        await tester.pumpAndSettle();

        final remarksField = find.widgetWithText(
          TextFormField,
          'Remarks / Slip # (Optional)',
        );
        await tester.enterText(remarksField, 'Bilty #99281');
        await tester.pumpAndSettle();

        await tester.tap(find.text('Post Direct Expense'));
        await tester.pumpAndSettle();

        expect(fake.lastDraft, isNotNull);
        expect(fake.lastDealId, equals(dealId));
        expect(fake.lastDraft!.accountId, equals(accountId));
        expect(fake.lastDraft!.totalAmount.paisa, equals(7500000));
        expect(fake.lastDraft!.lines, hasLength(1));
        expect(
          fake.lastDraft!.lines.first.category,
          equals(ExpenseCategory.freight),
        );
        expect(fake.lastDraft!.lines.first.notes, equals('Bilty #99281'));
      },
    );

    testWidgets(
      'shows error banner when service throws InsufficientFundsFailure',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final db = AppDatabase.forTesting(NativeDatabase.memory());
        addTearDown(db.close);
        final fake = FakeExpenseService(db);
        fake.shouldThrowInsufficientFunds = true;

        await tester.pumpWidget(
          createWidget(
            fakeService: fake,
            database: db,
            preselectedAccount: accountId,
          ),
        );
        await tester.pumpAndSettle();

        final amountField = find.widgetWithText(
          TextFormField,
          'Amount (PKR) *',
        );
        await tester.enterText(amountField, '900000');
        await tester.pumpAndSettle();

        await tester.tap(find.text('Post Direct Expense'));
        await tester.pumpAndSettle();

        expect(
          find.text(
            'Insufficient funds in paying account for direct expenses.',
          ),
          findsOneWidget,
        );
      },
    );
  });
}
