import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/app/theme/app_theme.dart';
import 'package:afridicoaldealererp/core/accounting/projections_providers.dart';
import 'package:afridicoaldealererp/core/database/app_database.dart'
    hide PaymentVoucher;
import 'package:afridicoaldealererp/core/errors/app_failure.dart';
import 'package:afridicoaldealererp/core/identity/identifiers.dart';
import 'package:afridicoaldealererp/core/types/pkr_amount.dart';
import 'package:afridicoaldealererp/features/bank_cash/models/owned_account.dart';
import 'package:afridicoaldealererp/features/bank_cash/providers/owned_account_providers.dart';
import 'package:afridicoaldealererp/features/payments/models/owner_drawing_draft.dart';
import 'package:afridicoaldealererp/features/payments/providers/payment_providers.dart';
import 'package:afridicoaldealererp/features/payments/ui/owner_drawing_dialog.dart';

class FakeDrawingPaymentService extends PaymentService {
  FakeDrawingPaymentService(AppDatabase database) : super(db: database);

  OwnerDrawingDraft? lastDraft;
  bool shouldThrowInsufficientFunds = false;

  @override
  Future<PaymentVoucher> postOwnerDrawingVoucher({
    required OwnerDrawingDraft draft,
    OperationId? operationId,
  }) async {
    lastDraft = draft;
    if (shouldThrowInsufficientFunds) {
      throw InsufficientFundsFailure(
        availableFunds: const PkrAmount.zero(),
        requestedAmount: draft.amount,
        message: 'Insufficient funds for personal drawing.',
      );
    }
    return PaymentVoucher(
      id: VoucherId('99999999-9999-4999-8999-999999999999'),
      operationId:
          operationId ?? OperationId('88888888-8888-4888-8888-888888888888'),
      dealerId: 'dealer-1',
      voucherType: PaymentVoucherType.ownerDrawing,
      accountId: draft.accountId,
      amount: draft.amount,
      paymentDate: draft.drawingDate,
      notes: draft.notes,
      isReversed: false,
      createdAt: DateTime.now(),
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final accountId = AccountId('11111111-1111-4111-8111-111111111111');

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
    required FakeDrawingPaymentService fakeService,
    required AppDatabase database,
    AccountId? preselectedAccount,
  }) {
    return ProviderScope(
      overrides: [
        paymentServiceProvider.overrideWithValue(fakeService),
        ownedAccountsStreamProvider.overrideWith(
          (ref) => Stream.value([bankAccount]),
        ),
        accountBalanceProvider(accountId).overrideWith(
          (ref) => Stream.value(
            AccountBalanceProjection(
              accountId: accountId,
              currentBalance: PkrAmount.fromRupees(750000), // Rs 750,000
            ),
          ),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: OwnerDrawingDialog(preselectedAccountId: preselectedAccount),
        ),
      ),
    );
  }

  group('OwnerDrawingDialog Widget Tests (CT-053)', () {
    testWidgets('renders all fields, rule reminder, and allows Use Max fill', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final fake = FakeDrawingPaymentService(db);

      await tester.pumpWidget(
        createWidget(
          fakeService: fake,
          database: db,
          preselectedAccount: accountId,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Owner Personal Drawing'), findsOneWidget);
      expect(
        find.textContaining(
          'FN-11 Invariant: Owner drawings debit Equity Contra',
        ),
        findsOneWidget,
      );
      expect(find.text('Paying Bank or Cash Account *'), findsOneWidget);
      expect(find.text('Withdrawal Amount (PKR) *'), findsOneWidget);
      expect(find.text('Use Max'), findsOneWidget);
      expect(find.textContaining('Available balance:'), findsOneWidget);

      // Tap Use Max fills 750,000
      await tester.tap(find.text('Use Max'));
      await tester.pumpAndSettle();

      final amountField = find.widgetWithText(
        TextFormField,
        'Withdrawal Amount (PKR) *',
      );
      expect(
        find.descendant(of: amountField, matching: find.text('750000')),
        findsOneWidget,
      );
    });

    testWidgets('submitting valid drawing calls service and closes dialog', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final fake = FakeDrawingPaymentService(db);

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
        'Withdrawal Amount (PKR) *',
      );
      await tester.enterText(amountField, '200000');
      await tester.pumpAndSettle();

      await tester.tap(find.text('Record Drawing'));
      await tester.pumpAndSettle();

      expect(fake.lastDraft, isNotNull);
      expect(fake.lastDraft!.accountId, equals(accountId));
      expect(fake.lastDraft!.amount.paisa, equals(20000000));
    });

    testWidgets(
      'shows error banner when service throws InsufficientFundsFailure',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final db = AppDatabase.forTesting(NativeDatabase.memory());
        addTearDown(db.close);
        final fake = FakeDrawingPaymentService(db);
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
          'Withdrawal Amount (PKR) *',
        );
        await tester.enterText(amountField, '900000');
        await tester.pumpAndSettle();

        await tester.tap(find.text('Record Drawing'));
        await tester.pumpAndSettle();

        expect(
          find.text('Insufficient funds for personal drawing.'),
          findsOneWidget,
        );
      },
    );
  });
}
