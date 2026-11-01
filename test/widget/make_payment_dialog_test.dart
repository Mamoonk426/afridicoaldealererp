import 'package:afridicoaldealererp/features/sync/providers/sync_dashboard_providers.dart';
import 'package:afridicoaldealererp/features/sync/models/sync_summary_stats.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/app/theme/app_theme.dart';
import 'package:afridicoaldealererp/core/accounting/projections_providers.dart';
import 'package:afridicoaldealererp/core/database/app_database.dart'
    hide Deal, Party, PaymentVoucher;
import 'package:afridicoaldealererp/core/errors/app_failure.dart';
import 'package:afridicoaldealererp/core/identity/identifiers.dart';
import 'package:afridicoaldealererp/core/types/pkr_amount.dart';
import 'package:afridicoaldealererp/features/bank_cash/models/owned_account.dart';
import 'package:afridicoaldealererp/features/bank_cash/providers/owned_account_providers.dart';
import 'package:afridicoaldealererp/features/deals/providers/deal_providers.dart';
import 'package:afridicoaldealererp/features/parties/providers/party_providers.dart';
import 'package:afridicoaldealererp/features/payments/providers/payment_providers.dart';
import 'package:afridicoaldealererp/features/payments/ui/make_payment_screen.dart';

class FakePaymentService extends PaymentService {
  FakePaymentService(AppDatabase database) : super(db: database);

  MakePaymentDraft? lastDraft;
  bool shouldThrowInsufficientFunds = false;

  @override
  Future<PaymentVoucher> postMakePaymentVoucher({
    required MakePaymentDraft draft,
    OperationId? operationId,
  }) async {
    lastDraft = draft;
    if (shouldThrowInsufficientFunds) {
      throw InsufficientFundsFailure(
        availableFunds: const PkrAmount.zero(),
        requestedAmount: draft.amount,
        message:
            'Insufficient funds: Available Rs 0, requested ${draft.amount.formatPkr()}.',
      );
    }
    return PaymentVoucher(
      id: VoucherId('99999999-9999-4999-8999-999999999999'),
      operationId:
          operationId ?? OperationId('88888888-8888-4888-8888-888888888888'),
      dealerId: 'dealer-1',
      voucherType: PaymentVoucherType.partyPaymentMade,
      accountId: draft.accountId,
      partyId: draft.partyId,
      dealId: draft.dealId,
      amount: draft.amount,
      paymentDate: draft.paymentDate,
      notes: draft.notes,
      isReversed: false,
      createdAt: DateTime.now(),
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final accountId = AccountId('11111111-1111-4111-8111-111111111111');
  final supplierPartyId = PartyId('22222222-2222-4222-8222-222222222222');
  final dealId = DealId('33333333-3333-4333-8333-333333333333');

  final testAccount = OwnedAccount(
    id: accountId,
    dealerId: 'dealer-1',
    type: OwnedAccountType.bank,
    label: 'Meezan Bank Operations',
    bankName: 'Meezan Bank',
    accountNumber: '0101-01020304',
    isSystemCash: false,
    createdAt: DateTime.now(),
  );

  final testParty = Party(
    id: supplierPartyId,
    dealerId: 'dealer-1',
    name: 'Balochistan Mining Corp',
    normalizedName: 'balochistan mining corp',
    isCustomer: false,
    isSupplier: true,
    createdAt: DateTime.now(),
    updatedAt: DateTime.now(),
  );

  final testDeal = Deal(
    id: dealId,
    dealerId: 'dealer-1',
    dealNumber: 'D-KBL-000042',
    devicePrefix: 'KBL',
    localSequence: 42,
    status: DealStatus.completed,
    isReversed: false,
    createdAt: DateTime.now(),
    updatedAt: DateTime.now(),
  );

  Widget createWidget({
    required FakePaymentService fakePaymentService,
    required AppDatabase database,
    Widget? child,
    PartyId? preselectedPartyId,
    DealId? preselectedDealId,
    AccountId? preselectedAccountId,
    PkrAmount? initialAmount,
  }) {
    return ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(database),
        syncSummaryStatsProvider.overrideWithValue(
          const SyncSummaryStats.empty(isOnline: false),
        ),
        partyBalanceProvider(supplierPartyId).overrideWith(
          (ref) => Stream.value(
            PartyBalanceProjection(
              partyId: supplierPartyId,
              signedNetBalance: const PkrAmount.zero(),
            ),
          ),
        ),
        paymentServiceProvider.overrideWithValue(fakePaymentService),
        ownedAccountsStreamProvider.overrideWith(
          (ref) => Stream.value([testAccount]),
        ),
        partiesStreamProvider.overrideWith((ref) => Stream.value([testParty])),
        dealsStreamProvider.overrideWith((ref) => Stream.value([testDeal])),
        accountBalanceProvider(accountId).overrideWith(
          (ref) => Stream.value(
            AccountBalanceProjection(
              accountId: accountId,
              currentBalance: PkrAmount.fromRupees(1500000),
            ),
          ),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body:
              child ??
              Builder(
                builder: (context) => ElevatedButton(
                  onPressed: () => MakePaymentScreen.open(
                    context,
                    preselectedPartyId: preselectedPartyId,
                    preselectedDealId: preselectedDealId,
                    preselectedAccountId: preselectedAccountId,
                    initialAmount: initialAmount,
                  ),
                  child: const Text('Open Dialog'),
                ),
              ),
        ),
      ),
    );
  }

  group('MakePaymentScreen Widget Tests (CT-045)', () {
    late AppDatabase db;

    setUp(() {
      db = AppDatabase.forTesting(NativeDatabase.memory());
    });

    tearDown(() async {
      await db.close();
    });

    testWidgets(
      'renders all form fields, available funds, and unreferenced guidance badge',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(() async {
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump();
        });

        final fakeService = FakePaymentService(db);
        await tester.pumpWidget(
          createWidget(fakePaymentService: fakeService, database: db),
        );

        await tester.tap(find.text('Open Dialog'));
        await tester.pumpAndSettle();

        expect(find.text('Make Payment Voucher'), findsOneWidget);
        expect(find.text('Paying Account (Source) *'), findsOneWidget);
        expect(find.textContaining('Available: Rs 1,500,000'), findsOneWidget);
        expect(find.text('Payee Supplier / Party *'), findsOneWidget);
        expect(find.text('Amount (PKR) *'), findsOneWidget);
        expect(find.text('Payment Date *'), findsOneWidget);
        expect(find.text('Deal Reference (Optional)'), findsOneWidget);

        // FN-04 Information badge
        expect(
          find.textContaining(
            'Unreferenced payment: Updates party balance and account only',
          ),
          findsOneWidget,
        );
        expect(find.text('Post Make Voucher'), findsOneWidget);
      },
    );

    testWidgets(
      'validates positive amount when submitting empty or zero amount',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(() async {
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump();
        });

        final fakeService = FakePaymentService(db);
        await tester.pumpWidget(
          createWidget(fakePaymentService: fakeService, database: db),
        );

        await tester.tap(find.text('Open Dialog'));
        await tester.pumpAndSettle();

        // Tap Post without entering amount
        await tester.tap(find.text('Post Make Voucher'));
        await tester.pumpAndSettle();

        expect(find.text('Enter amount'), findsOneWidget);
        expect(fakeService.lastDraft, isNull);
      },
    );

    testWidgets(
      'successfully posts unreferenced make payment voucher (FN-04)',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(() async {
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump();
        });

        final fakeService = FakePaymentService(db);
        await tester.pumpWidget(
          createWidget(
            fakePaymentService: fakeService,
            database: db,
            preselectedPartyId: supplierPartyId,
            preselectedAccountId: accountId,
          ),
        );

        await tester.tap(find.text('Open Dialog'));
        await tester.pumpAndSettle();

        // Enter amount: 450000
        await tester.enterText(find.byType(TextFormField).first, '450000');
        await tester.pump();

        // Enter notes
        await tester.enterText(
          find.byType(TextFormField).last,
          'Cheque #119280',
        );
        await tester.pump();

        // Submit
        await tester.tap(find.text('Post Make Voucher'));
        await tester.pumpAndSettle();

        // Verify draft captured by service
        expect(fakeService.lastDraft, isNotNull);
        final draft = fakeService.lastDraft!;
        expect(draft.accountId, equals(accountId));
        expect(draft.partyId, equals(supplierPartyId));
        expect(draft.dealId, isNull); // FN-04: unreferenced
        expect(draft.amount.paisa, equals(45000000));
        expect(draft.notes, equals('Cheque #119280'));

        // Verify dialog dismissed and success message shown
        expect(find.text('Make Payment Voucher'), findsNothing);
        expect(
          find.textContaining('Payment voucher posted successfully!'),
          findsOneWidget,
        );
      },
    );

    testWidgets('displays error snackbar when insufficient funds occur', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
      });

      final fakeService = FakePaymentService(db);
      fakeService.shouldThrowInsufficientFunds = true;

      await tester.pumpWidget(
        createWidget(
          fakePaymentService: fakeService,
          database: db,
          preselectedPartyId: supplierPartyId,
          preselectedAccountId: accountId,
        ),
      );

      await tester.tap(find.text('Open Dialog'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextFormField).first, '500000');
      await tester.pump();

      await tester.tap(find.text('Post Make Voucher'));
      await tester.pumpAndSettle();

      // Error message shown
      expect(find.textContaining('Insufficient funds'), findsOneWidget);
    });
  });
}
