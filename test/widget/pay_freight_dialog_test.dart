import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/app/theme/app_theme.dart';
import 'package:afridicoaldealererp/core/accounting/projections_providers.dart';
import 'package:afridicoaldealererp/core/identity/identifiers.dart';
import 'package:afridicoaldealererp/core/types/pkr_amount.dart';
import 'package:afridicoaldealererp/core/types/weight_mt.dart';
import 'package:afridicoaldealererp/features/bank_cash/models/owned_account.dart';
import 'package:afridicoaldealererp/features/bank_cash/providers/owned_account_providers.dart';
import 'package:afridicoaldealererp/features/expenses/providers/expense_providers.dart';
import 'package:afridicoaldealererp/features/expenses/ui/pay_freight_screen.dart';

class FakeFreightExpenseService implements ExpenseService {
  FreightPaymentDraft? capturedDraft;

  @override
  Future<ExpenseVoucher> postTransportFreightPayment({
    required FreightPaymentDraft draft,
    OperationId? operationId,
  }) async {
    capturedDraft = draft;
    return ExpenseVoucher(
      id: 'voucher-999',
      operationId: operationId ?? OperationId('op-999'),
      dealerId: 'dealer-1',
      accountId: draft.accountId,
      totalAmount: draft.amount,
      expenseDate: draft.paymentDate,
      description: 'Transport Freight: D-DSK-000001',
      isReversed: false,
      createdAt: DateTime.now(),
      lines: [],
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group('PayFreightScreen Widget Tests (CT-065)', () {
    final dealId = DealId('11111111-1111-4111-8111-111111111111');
    final accountId = AccountId('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa');

    final testAccount = OwnedAccount(
      id: accountId,
      dealerId: 'dealer-1',
      type: OwnedAccountType.bank,
      label: 'Meezan Bank Main',
      bankName: 'Meezan Bank',
      accountNumber: '0101-01020304',
      isSystemCash: false,
      createdAt: DateTime(2026, 10, 1),
    );

    final testBalance = AccountBalanceProjection(
      accountId: accountId,
      currentBalance: PkrAmount.fromRupees(500000),
    );

    late FakeFreightExpenseService fakeService;

    setUp(() {
      fakeService = FakeFreightExpenseService();
    });

    Widget createSubject({WeightMt? loadingWeight, WeightMt? deliveredWeight}) {
      return ProviderScope(
        overrides: [
          expenseServiceProvider.overrideWithValue(fakeService),
          ownedAccountsStreamProvider.overrideWith(
            (ref) => Stream.value([testAccount]),
          ),
          accountBalanceProvider(accountId)
              .overrideWith((ref) => Stream.value(testBalance)),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: PayFreightScreen(
              dealId: dealId,
              dealNumber: 'D-DSK-000001',
              truckPlate: 'TK-7744',
              driverName: 'Gul Muhammad',
              driverPhone: '03001234567',
              loadingWeight: loadingWeight ?? WeightMt.fromMt(30.0),
              deliveredWeight: deliveredWeight ?? WeightMt.fromMt(29.5),
            ),
          ),
        ),
      );
    }

    testWidgets(
      'renders dialog header, truck context, and AC-04 invariant notice',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(800, 900));
        await tester.pumpWidget(createSubject());
        await tester.pumpAndSettle();

        expect(find.text('Pay Transport Freight'), findsOneWidget);
        expect(
          find.text('Deal D-DSK-000001 • Direct Landed Cost'),
          findsOneWidget,
        );
        expect(find.textContaining('Truck: TK-7744'), findsOneWidget);
        expect(find.textContaining('Driver: Gul Muhammad'), findsOneWidget);
        expect(
          find.textContaining('Paid freight reduces the selected'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'dynamic rate per MT calculation automatically updates total freight',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(800, 900));
        await tester.pumpWidget(
          createSubject(
            loadingWeight: WeightMt.fromMt(30.0),
            deliveredWeight: WeightMt.fromMt(29.5),
          ),
        );
        await tester.pumpAndSettle();

        // Enter freight rate: Rs 2,500 / MT
        final rateField = find.widgetWithText(
          TextFormField,
          'Freight Rate (Rs / MT) *',
        );
        expect(rateField, findsOneWidget);

        await tester.enterText(rateField, '2500');
        await tester.pumpAndSettle();

        // Delivered weight is 29.5 MT -> 2500 * 29.5 = 73,750
        expect(
          find.text(PkrAmount.fromRupees(73750).formatPkr()),
          findsOneWidget,
        );

        // Tap loading weight chip (30.0 MT)
        await tester.tap(find.textContaining('Loading (30.000 MT)'));
        await tester.pumpAndSettle();

        // 2500 * 30.0 = 75,000
        expect(
          find.text(PkrAmount.fromRupees(75000).formatPkr()),
          findsOneWidget,
        );
      },
    );

    testWidgets('switches to Lumpsum mode and updates amount', (tester) async {
      await tester.binding.setSurfaceSize(const Size(800, 900));
      await tester.pumpWidget(createSubject());
      await tester.pumpAndSettle();

      // Switch to Lumpsum
      await tester.tap(find.text('Lumpsum Amount'));
      await tester.pumpAndSettle();

      final lumpsumField = find.widgetWithText(
        TextFormField,
        'Total Freight Amount (Rs) *',
      );
      expect(lumpsumField, findsOneWidget);

      await tester.enterText(lumpsumField, '68000');
      await tester.pumpAndSettle();

      expect(
        find.text(PkrAmount.fromRupees(68000).formatPkr()),
        findsOneWidget,
      );
    });

    testWidgets(
      'submits valid transport freight payment draft with bilty details',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(800, 900));
        await tester.pumpWidget(createSubject());
        await tester.pumpAndSettle();

        // Enter rate
        final rateField = find.widgetWithText(
          TextFormField,
          'Freight Rate (Rs / MT) *',
        );
        await tester.enterText(rateField, '2000');

        // Select account
        await tester.tap(find.byType(DropdownButtonFormField<AccountId>));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Meezan Bank Main (Bank)').last);
        await tester.pumpAndSettle();

        // Enter bilty #
        final biltyField = find.widgetWithText(
          TextFormField,
          'Bilty / LR # (Optional)',
        );
        await tester.enterText(biltyField, 'BL-7701');

        // Enter transporter
        final transporterField = find.widgetWithText(
          TextFormField,
          'Transporter / Company (Optional)',
        );
        await tester.enterText(transporterField, 'Bolan Express');
        await tester.pumpAndSettle();

        // Submit
        await tester.tap(find.text('Post Freight Payment'));
        await tester.pumpAndSettle();

        expect(fakeService.capturedDraft, isNotNull);
        expect(fakeService.capturedDraft!.dealId, equals(dealId));
        expect(fakeService.capturedDraft!.accountId, equals(accountId));
        expect(fakeService.capturedDraft!.biltyNumber, equals('BL-7701'));
        expect(
          fakeService.capturedDraft!.transporterName,
          equals('Bolan Express'),
        );
        expect(
          fakeService.capturedDraft!.amount,
          equals(PkrAmount.fromRupees(59000)),
        ); // 2000 * 29.5 MT
      },
    );
  });
}
