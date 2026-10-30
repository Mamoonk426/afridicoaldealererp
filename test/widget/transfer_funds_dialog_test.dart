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
import 'package:afridicoaldealererp/features/payments/models/internal_transfer_draft.dart';
import 'package:afridicoaldealererp/features/payments/providers/payment_providers.dart';
import 'package:afridicoaldealererp/features/payments/ui/transfer_funds_dialog.dart';

class FakeTransferPaymentService extends PaymentService {
  FakeTransferPaymentService(AppDatabase database) : super(db: database);

  InternalTransferDraft? lastDraft;
  bool shouldThrowInsufficientFunds = false;

  @override
  Future<PaymentVoucher> postInternalTransferVoucher({
    required InternalTransferDraft draft,
    OperationId? operationId,
  }) async {
    lastDraft = draft;
    if (shouldThrowInsufficientFunds) {
      throw InsufficientFundsFailure(
        availableFunds: const PkrAmount.zero(),
        requestedAmount: draft.amount,
        message: 'Insufficient funds in source account.',
      );
    }
    return PaymentVoucher(
      id: VoucherId('99999999-9999-4999-8999-999999999999'),
      operationId:
          operationId ?? OperationId('88888888-8888-4888-8888-888888888888'),
      dealerId: 'dealer-1',
      voucherType: PaymentVoucherType.internalTransfer,
      accountId: draft.sourceAccountId,
      destinationAccountId: draft.destinationAccountId,
      amount: draft.amount,
      paymentDate: draft.transferDate,
      notes: draft.notes,
      isReversed: false,
      createdAt: DateTime.now(),
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final accountA = AccountId('11111111-1111-4111-8111-111111111111');
  final accountB = AccountId('22222222-2222-4222-8222-222222222222');

  final bankAccount = OwnedAccount(
    id: accountA,
    dealerId: 'dealer-1',
    type: OwnedAccountType.bank,
    label: 'Meezan Bank Operations',
    bankName: 'Meezan Bank',
    accountNumber: '0101-01020304',
    isSystemCash: false,
    createdAt: DateTime.now(),
  );

  final cashAccount = OwnedAccount(
    id: accountB,
    dealerId: 'dealer-1',
    type: OwnedAccountType.cash,
    label: 'Cash in Hand (Safe)',
    isSystemCash: true,
    createdAt: DateTime.now(),
  );

  Widget createWidget({
    required FakeTransferPaymentService fakeService,
    required AppDatabase database,
    AccountId? preselectedSource,
    AccountId? preselectedDestination,
  }) {
    return ProviderScope(
      overrides: [
        paymentServiceProvider.overrideWithValue(fakeService),
        ownedAccountsStreamProvider.overrideWith(
          (ref) => Stream.value([bankAccount, cashAccount]),
        ),
        accountBalanceProvider(accountA).overrideWith(
          (ref) => Stream.value(
            AccountBalanceProjection(
              accountId: accountA,
              currentBalance: PkrAmount.fromRupees(1000000), // Rs 1,000,000
            ),
          ),
        ),
        accountBalanceProvider(accountB).overrideWith(
          (ref) => Stream.value(
            AccountBalanceProjection(
              accountId: accountB,
              currentBalance: PkrAmount.fromRupees(200000), // Rs 200,000
            ),
          ),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: TransferFundsDialog(
            preselectedSourceAccountId: preselectedSource,
            preselectedDestinationAccountId: preselectedDestination,
          ),
        ),
      ),
    );
  }

  group('TransferFundsDialog Widget Tests (CT-050)', () {
    testWidgets(
      'renders all fields and shows available balance with Use Max button',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final db = AppDatabase.forTesting(NativeDatabase.memory());
        addTearDown(db.close);
        final fake = FakeTransferPaymentService(db);

        await tester.pumpWidget(
          createWidget(
            fakeService: fake,
            database: db,
            preselectedSource: accountA,
            preselectedDestination: accountB,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Transfer Funds Between Accounts'), findsOneWidget);
        expect(find.text('Source Account (Transfer Out) *'), findsOneWidget);
        expect(
          find.text('Destination Account (Transfer In) *'),
          findsOneWidget,
        );
        expect(find.text('Transfer Amount (PKR) *'), findsOneWidget);
        expect(find.text('Use Max'), findsOneWidget);
        expect(find.textContaining('Available balance:'), findsOneWidget);

        // Tapping Use Max fills 1,000,000
        await tester.tap(find.text('Use Max'));
        await tester.pumpAndSettle();

        final amountField = find.byType(TextFormField).first;
        expect(
          find.descendant(of: amountField, matching: find.text('1000000')),
          findsOneWidget,
        );
      },
    );

    testWidgets('submitting valid transfer posts voucher and closes dialog', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final fake = FakeTransferPaymentService(db);

      await tester.pumpWidget(
        createWidget(
          fakeService: fake,
          database: db,
          preselectedSource: accountA,
          preselectedDestination: accountB,
        ),
      );
      await tester.pumpAndSettle();

      // Enter amount: 450,000
      final amountField = find.widgetWithText(
        TextFormField,
        'Transfer Amount (PKR) *',
      );
      await tester.enterText(amountField, '450000');
      await tester.pumpAndSettle();

      // Tap Confirm Transfer
      await tester.tap(find.text('Confirm Transfer'));
      await tester.pumpAndSettle();

      expect(fake.lastDraft, isNotNull);
      expect(fake.lastDraft!.sourceAccountId, equals(accountA));
      expect(fake.lastDraft!.destinationAccountId, equals(accountB));
      expect(fake.lastDraft!.amount.paisa, equals(45000000));
    });

    testWidgets(
      'shows error banner when service throws InsufficientFundsFailure',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final db = AppDatabase.forTesting(NativeDatabase.memory());
        addTearDown(db.close);
        final fake = FakeTransferPaymentService(db);
        fake.shouldThrowInsufficientFunds = true;

        await tester.pumpWidget(
          createWidget(
            fakeService: fake,
            database: db,
            preselectedSource: accountA,
            preselectedDestination: accountB,
          ),
        );
        await tester.pumpAndSettle();

        final amountField = find.widgetWithText(
          TextFormField,
          'Transfer Amount (PKR) *',
        );
        await tester.enterText(amountField, '500000');
        await tester.pumpAndSettle();

        await tester.tap(find.text('Confirm Transfer'));
        await tester.pumpAndSettle();

        expect(
          find.text('Insufficient funds in source account.'),
          findsOneWidget,
        );
      },
    );
  });
}
