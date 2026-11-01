import 'package:afridicoaldealererp/features/sync/providers/sync_dashboard_providers.dart';
import 'package:afridicoaldealererp/features/sync/models/sync_summary_stats.dart';
import 'package:drift/native.dart';
import 'package:afridicoaldealererp/core/accounting/projections_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/app/theme/app_theme.dart';
import 'package:afridicoaldealererp/core/database/app_database.dart'
    hide Deal, Party, PaymentVoucher;
import 'package:afridicoaldealererp/core/identity/identifiers.dart';
import 'package:afridicoaldealererp/core/types/pkr_amount.dart';
import 'package:afridicoaldealererp/features/bank_cash/models/owned_account.dart';
import 'package:afridicoaldealererp/features/bank_cash/providers/owned_account_providers.dart';
import 'package:afridicoaldealererp/features/deals/providers/deal_providers.dart';
import 'package:afridicoaldealererp/features/parties/providers/party_providers.dart';
import 'package:afridicoaldealererp/features/payments/providers/payment_providers.dart';
import 'package:afridicoaldealererp/features/payments/ui/receive_payment_screen.dart';

class FakePaymentService extends PaymentService {
  FakePaymentService(AppDatabase database) : super(db: database);

  ReceivePaymentDraft? lastDraft;

  @override
  Future<PaymentVoucher> postReceivePaymentVoucher({
    required ReceivePaymentDraft draft,
    OperationId? operationId,
  }) async {
    lastDraft = draft;
    return PaymentVoucher(
      id: VoucherId('99999999-9999-4999-8999-999999999999'),
      operationId:
          operationId ?? OperationId('88888888-8888-4888-8888-888888888888'),
      dealerId: 'dealer-1',
      voucherType: PaymentVoucherType.partyReceiptReceived,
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
  final partyId = PartyId('22222222-2222-4222-8222-222222222222');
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
    id: partyId,
    dealerId: 'dealer-1',
    name: 'Habibullah Power Ltd',
    normalizedName: 'habibullah power ltd',
    isCustomer: true,
    isSupplier: false,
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
        partyBalanceProvider(partyId).overrideWith(
          (ref) => Stream.value(
            PartyBalanceProjection(
              partyId: partyId,
              signedNetBalance: const PkrAmount.zero(),
            ),
          ),
        ),
        accountBalanceProvider(accountId).overrideWith(
          (ref) => Stream.value(
            AccountBalanceProjection(
              accountId: accountId,
              currentBalance: const PkrAmount.zero(),
            ),
          ),
        ),
        paymentServiceProvider.overrideWithValue(fakePaymentService),
        ownedAccountsStreamProvider.overrideWith(
          (ref) => Stream.value([testAccount]),
        ),
        partiesStreamProvider.overrideWith((ref) => Stream.value([testParty])),
        dealsStreamProvider.overrideWith((ref) => Stream.value([testDeal])),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body:
              child ??
              Builder(
                builder: (context) => ElevatedButton(
                  onPressed: () => ReceivePaymentScreen.open(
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

  group('ReceivePaymentScreen Widget Tests (CT-044)', () {
    late AppDatabase db;

    setUp(() {
      db = AppDatabase.forTesting(NativeDatabase.memory());
    });

    tearDown(() async {
      await db.close();
    });

    testWidgets(
      'renders all form fields and unreferenced payment information badge',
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

        expect(find.text('Receive Payment Voucher'), findsOneWidget);
        expect(find.text('Receiving Account *'), findsOneWidget);
        expect(find.text('Paying Customer / Party *'), findsOneWidget);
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
        expect(find.text('Post Receive Voucher'), findsOneWidget);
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
        await tester.tap(find.text('Post Receive Voucher'));
        await tester.pumpAndSettle();

        expect(find.text('Enter amount'), findsOneWidget);
        expect(fakeService.lastDraft, isNull);
      },
    );

    testWidgets(
      'successfully posts unreferenced receive payment voucher (FN-04)',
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
            preselectedPartyId: partyId,
            preselectedAccountId: accountId,
          ),
        );

        await tester.tap(find.text('Open Dialog'));
        await tester.pumpAndSettle();

        // Enter amount: 350000
        await tester.enterText(find.byType(TextFormField).first, '350000');
        await tester.pump();

        // Enter notes
        await tester.enterText(
          find.byType(TextFormField).last,
          'Cheque #881920',
        );
        await tester.pump();

        // Submit
        await tester.tap(find.text('Post Receive Voucher'));
        await tester.pumpAndSettle();

        // Verify draft captured by service
        expect(fakeService.lastDraft, isNotNull);
        final draft = fakeService.lastDraft!;
        expect(draft.accountId, equals(accountId));
        expect(draft.partyId, equals(partyId));
        expect(draft.dealId, isNull); // FN-04: unreferenced
        expect(draft.amount.paisa, equals(35000000));
        expect(draft.notes, equals('Cheque #881920'));

        // Verify dialog dismissed and success message shown
        expect(find.text('Receive Payment Voucher'), findsNothing);
        expect(
          find.textContaining('Payment voucher posted successfully!'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'successfully posts deal-referenced receive payment voucher (FN-05)',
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
            preselectedPartyId: partyId,
            preselectedDealId: dealId,
            preselectedAccountId: accountId,
            initialAmount: PkrAmount.fromRupees(500000),
          ),
        );

        await tester.tap(find.text('Open Dialog'));
        await tester.pumpAndSettle();

        // Deal reference badge shows FN-05 message
        expect(
          find.textContaining(
            'Deal-referenced payment: Directly links collection to the selected deal',
          ),
          findsOneWidget,
        );

        // Submit
        await tester.tap(find.text('Post Receive Voucher'));
        await tester.pumpAndSettle();

        // Verify draft has deal reference
        expect(fakeService.lastDraft, isNotNull);
        final draft = fakeService.lastDraft!;
        expect(draft.dealId, equals(dealId));
        expect(draft.amount.paisa, equals(50000000));
      },
    );
  });
}
