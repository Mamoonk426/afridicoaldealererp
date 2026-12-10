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

    testWidgets(
      'restricts deal reference selector to deals supplied by selected party and hides it for non-supplier payees',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(() async {
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump();
        });

        final fakeService = FakePaymentService(db);
        final otherSupplierId = PartyId('44444444-4444-4444-8444-444444444444');
        final transporterId = PartyId('55555555-5555-4555-8555-555555555555');
        final deal2Id = DealId('66666666-6666-4666-8666-666666666666');

        final transporterParty = Party(
          id: transporterId,
          dealerId: 'dealer-1',
          name: 'Khyber Freight Transporters',
          normalizedName: 'khyber freight transporters',
          isSupplier: false,
          isCustomer: false,
          isTransporter: true,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        );
        final deal2 = Deal(
          id: deal2Id,
          dealerId: 'dealer-1',
          dealNumber: 'D-KBL-000099',
          devicePrefix: 'KBL',
          localSequence: 99,
          status: DealStatus.pendingSale,
          isReversed: false,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        );

        final now = DateTime.utc(2026, 10, 10);
        await db
            .into(db.parties)
            .insert(
              PartiesCompanion.insert(
                id: supplierPartyId.value,
                dealerId: 'dealer-1',
                name: testParty.name,
                normalizedName: testParty.normalizedName,
                createdAt: now,
                updatedAt: now,
              ),
            );
        await db
            .into(db.parties)
            .insert(
              PartiesCompanion.insert(
                id: otherSupplierId.value,
                dealerId: 'dealer-1',
                name: 'Other Supplier',
                normalizedName: 'other supplier',
                createdAt: now,
                updatedAt: now,
              ),
            );
        await db
            .into(db.deals)
            .insert(
              DealsCompanion.insert(
                id: dealId.value,
                dealerId: 'dealer-1',
                dealNumber: testDeal.dealNumber,
                devicePrefix: 'KBL',
                localSequence: 42,
                status: 'completed',
                createdAt: now,
                updatedAt: now,
              ),
            );
        await db
            .into(db.deals)
            .insert(
              DealsCompanion.insert(
                id: deal2Id.value,
                dealerId: 'dealer-1',
                dealNumber: deal2.dealNumber,
                devicePrefix: 'KBL',
                localSequence: 99,
                status: 'pending_sale',
                createdAt: now,
                updatedAt: now,
              ),
            );
        await db
            .into(db.purchases)
            .insert(
              PurchasesCompanion.insert(
                id: 'pur-42',
                dealId: dealId.value,
                supplierPartyId: supplierPartyId.value,
                purchaseDate: '2026-10-10',
                purchasedWeightKg: 10000,
                ratePaisaPerMt: 1000000,
                totalAmountPaisa: 10000000,
                status: 'posted',
                createdAt: now,
              ),
            );
        await db
            .into(db.purchases)
            .insert(
              PurchasesCompanion.insert(
                id: 'pur-99',
                dealId: deal2Id.value,
                supplierPartyId: otherSupplierId.value,
                purchaseDate: '2026-10-10',
                purchasedWeightKg: 10000,
                ratePaisaPerMt: 1000000,
                totalAmountPaisa: 10000000,
                status: 'posted',
                createdAt: now,
              ),
            );

        // 1. Preselected supplier sees Deal 42, NOT Deal 99 (owned by otherSupplierId)
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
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
              partyBalanceProvider(transporterId).overrideWith(
                (ref) => Stream.value(
                  PartyBalanceProjection(
                    partyId: transporterId,
                    signedNetBalance: const PkrAmount.zero(),
                  ),
                ),
              ),
              paymentServiceProvider.overrideWithValue(fakeService),
              ownedAccountsStreamProvider.overrideWith(
                (ref) => Stream.value([testAccount]),
              ),
              partiesStreamProvider.overrideWith(
                (ref) => Stream.value([testParty, transporterParty]),
              ),
              dealsStreamProvider.overrideWith(
                (ref) => Stream.value([testDeal, deal2]),
              ),
              dealSupplierMapProvider.overrideWith(
                (ref) async => {
                  dealId: supplierPartyId,
                  deal2Id: otherSupplierId,
                },
              ),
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
              home: MakePaymentScreen(
                preselectedPartyId: supplierPartyId,
                preselectedDealId: dealId,
                preselectedAccountId: accountId,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Deal Reference (Optional)'), findsOneWidget);
        expect(find.textContaining('D-KBL-000042'), findsOneWidget);
        expect(find.textContaining('D-KBL-000099'), findsNothing);

        // 2. Switching to transporter (not supplier for any deal) hides the selector
        // and submits dealId == null even though preselectedDealId was Deal 42.
        await tester.tap(find.text('Balochistan Mining Corp').first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Khyber Freight Transporters').last);
        await tester.pumpAndSettle();

        expect(find.text('Deal Reference (Optional)'), findsNothing);

        await tester.enterText(find.byType(TextFormField).first, '25000');
        await tester.pump();
        await tester.tap(find.text('Post Make Voucher'));
        await tester.pumpAndSettle();

        expect(fakeService.lastDraft, isNotNull);
        expect(fakeService.lastDraft!.partyId, transporterId);
        expect(fakeService.lastDraft!.dealId, isNull);
      },
    );
  });
}
