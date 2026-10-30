import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/core/accounting/journal_draft.dart';
import 'package:afridicoaldealererp/core/accounting/projections_models.dart';
import 'package:afridicoaldealererp/core/accounting/projections_service.dart';
import 'package:afridicoaldealererp/core/database/app_database.dart';
import 'package:afridicoaldealererp/core/database/unit_of_work.dart';
import 'package:afridicoaldealererp/core/identity/identifiers.dart';
import 'package:afridicoaldealererp/core/identity/uuid_service.dart';
import 'package:afridicoaldealererp/core/types/types.dart';
import 'package:afridicoaldealererp/features/deals/models/deal_status.dart';
import 'package:afridicoaldealererp/features/payments/models/make_payment_draft.dart';
import 'package:afridicoaldealererp/features/payments/models/receive_payment_draft.dart';
import 'package:afridicoaldealererp/features/payments/services/payment_service.dart';

void main() {
  group('CT-046 DealSettlementProjection Unit Tests', () {
    late AppDatabase db;
    late UuidService uuidService;
    late UnitOfWork uow;
    late PaymentService paymentService;
    late ProjectionsService projections;

    final accountId = AccountId('11111111-1111-4111-8111-111111111111');
    final supplierPartyId = PartyId('22222222-2222-4222-8222-222222222222');
    final customerPartyId = PartyId('33333333-3333-4333-8333-333333333333');
    final dealId = DealId('44444444-4444-4444-8444-444444444444');

    setUp(() async {
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
      db = AppDatabase.forTesting(NativeDatabase.memory());
      uuidService = const UuidService();
      uow = UnitOfWork(db: db, uuidService: uuidService);
      paymentService = PaymentService(
        db: db,
        unitOfWork: uow,
        uuidService: uuidService,
      );
      projections = ProjectionsService(db);

      final now = DateTime(2026, 10, 27);

      // Seed bank account with Rs. 5,000,000 initial capital
      await db
          .into(db.bankAccounts)
          .insert(
            BankAccountsCompanion.insert(
              id: accountId.value,
              dealerId: 'dealer-1',
              accountType: 'BANK',
              accountLabel: 'Meezan Bank - Main Operations',
              bankName: const Value('Meezan Bank'),
              createdAt: now,
            ),
          );

      await uow.executeCommand<void>(
        operationId: uuidService.generateOperationId(),
        aggregateType: 'ACCOUNT',
        aggregateId: accountId.value,
        eventType: 'OPENING_BALANCE_ESTABLISHED',
        journalEntry: JournalEntryDraft(
          memo: 'Initial deposit',
          lines: [
            JournalLineDraft.debit(
              accountId: accountId,
              accountType: AccountType.asset,
              amount: PkrAmount.fromRupees(5000000),
            ),
            JournalLineDraft.credit(
              accountType: AccountType.equity,
              amount: PkrAmount.fromRupees(5000000),
            ),
          ],
        ),
        payload: {},
        action: (ctx) async {},
      );

      // Seed supplier party
      await db
          .into(db.parties)
          .insert(
            PartiesCompanion.insert(
              id: supplierPartyId.value,
              dealerId: 'dealer-1',
              name: 'Balochistan Mines Corp',
              normalizedName: 'balochistan mines corp',
              isSupplier: const Value(true),
              createdAt: now,
              updatedAt: now,
            ),
          );

      // Seed customer party
      await db
          .into(db.parties)
          .insert(
            PartiesCompanion.insert(
              id: customerPartyId.value,
              dealerId: 'dealer-1',
              name: 'National Cement Ltd',
              normalizedName: 'national cement ltd',
              isCustomer: const Value(true),
              createdAt: now,
              updatedAt: now,
            ),
          );

      // Seed deal
      await db
          .into(db.deals)
          .insert(
            DealsCompanion.insert(
              id: dealId.value,
              dealerId: 'dealer-1',
              dealNumber: 'D-DSK-000046',
              devicePrefix: 'DSK',
              localSequence: 46,
              status: DealStatus.pendingSale.name,
              createdAt: now,
              updatedAt: now,
            ),
          );

      // Seed purchase of Rs. 1,000,000
      await db
          .into(db.purchases)
          .insert(
            PurchasesCompanion.insert(
              id: uuidService.generate(),
              dealId: dealId.value,
              supplierPartyId: supplierPartyId.value,
              purchaseDate: '2026-10-27',
              purchasedWeightKg: 40000, // 40 MT
              ratePaisaPerMt: 2500000, // Rs. 25,000 / MT
              totalAmountPaisa: 100000000, // Rs. 1,000,000.00
              status: 'confirmed',
              createdAt: now,
            ),
          );

      // Post purchase journal entry (Debit Inventory/Expense, Credit Supplier Liability)
      await uow.executeCommand<void>(
        operationId: uuidService.generateOperationId(),
        aggregateType: 'PURCHASE',
        aggregateId: dealId.value,
        eventType: 'PURCHASE_CONFIRMED',
        journalEntry: JournalEntryDraft(
          memo: 'Purchase coal D-DSK-000046',
          lines: [
            JournalLineDraft.debit(
              accountType: AccountType.asset,
              amount: PkrAmount.fromRupees(1000000),
            ),
            JournalLineDraft.credit(
              partyId: supplierPartyId,
              accountType: AccountType.liability,
              amount: PkrAmount.fromRupees(1000000),
            ),
          ],
        ),
        payload: {},
        action: (ctx) async {},
      );
    });

    tearDown(() async {
      await db.close();
    });

    test('initial state has supplier unpaid and no finalized sale', () async {
      final settlement = await projections.getDealSettlement(dealId);

      expect(settlement.dealId, equals(dealId));
      expect(settlement.purchasePayable.paisa, equals(100000000));
      expect(settlement.supplierPaidAmount.paisa, equals(0));
      expect(settlement.supplierRemainingBalance.paisa, equals(100000000));
      expect(
        settlement.supplierPaymentStatus,
        equals(DealPaymentStatus.unpaid),
      );

      expect(settlement.saleReceivable.paisa, equals(0));
      expect(settlement.customerCollectedAmount.paisa, equals(0));
      expect(settlement.customerRemainingBalance.paisa, equals(0));
      expect(
        settlement.customerCollectionStatus,
        equals(DealPaymentStatus.unpaid),
      );
    });

    test('FN-04 / FN-05 invariant: unreferenced vouchers do NOT alter deal settlement status', () async {
      // 1. Pay supplier Rs. 1,000,000 with dealId == null
      await paymentService.postMakePaymentVoucher(
        draft: MakePaymentDraft(
          accountId: accountId,
          partyId: supplierPartyId,
          dealId: null, // UNREFERENCED
          amount: PkrAmount.fromRupees(1000000),
          paymentDate: BusinessDate(2026, 10, 27),
          notes: 'Unreferenced advance to supplier',
        ),
      );

      // Supplier net balance is now 0 (settled)
      final supplierBal = await projections.getPartyBalance(supplierPartyId);
      expect(supplierBal.signedNetBalance.paisa, equals(0));

      // Deal settlement projection MUST remain Unpaid because voucher was unreferenced!
      final settlement = await projections.getDealSettlement(dealId);
      expect(settlement.supplierPaidAmount.paisa, equals(0));
      expect(settlement.supplierRemainingBalance.paisa, equals(100000000));
      expect(
        settlement.supplierPaymentStatus,
        equals(DealPaymentStatus.unpaid),
      );
    });

    test('supplier payment transitions: unpaid -> partial -> paid', () async {
      // Step 1: Partial payment of Rs. 400,000 explicitly linked to dealId
      await paymentService.postMakePaymentVoucher(
        draft: MakePaymentDraft(
          accountId: accountId,
          partyId: supplierPartyId,
          dealId: dealId,
          amount: PkrAmount.fromRupees(400000),
          paymentDate: BusinessDate(2026, 10, 27),
          notes: 'Partial supplier payment for D-DSK-000046',
        ),
      );

      var settlement = await projections.getDealSettlement(dealId);
      expect(settlement.supplierPaidAmount.paisa, equals(40000000));
      expect(settlement.supplierRemainingBalance.paisa, equals(60000000));
      expect(
        settlement.supplierPaymentStatus,
        equals(DealPaymentStatus.partial),
      );

      // Step 2: Remaining payment of Rs. 600,000 explicitly linked to dealId
      await paymentService.postMakePaymentVoucher(
        draft: MakePaymentDraft(
          accountId: accountId,
          partyId: supplierPartyId,
          dealId: dealId,
          amount: PkrAmount.fromRupees(600000),
          paymentDate: BusinessDate(2026, 10, 27),
          notes: 'Final supplier payment for D-DSK-000046',
        ),
      );

      settlement = await projections.getDealSettlement(dealId);
      expect(settlement.supplierPaidAmount.paisa, equals(100000000));
      expect(settlement.supplierRemainingBalance.paisa, equals(0));
      expect(settlement.supplierPaymentStatus, equals(DealPaymentStatus.paid));
    });

    test('overpayment clamps remaining balance to zero', () async {
      // Overpayment of Rs. 1,200,000 on a Rs. 1,000,000 purchase
      await paymentService.postMakePaymentVoucher(
        draft: MakePaymentDraft(
          accountId: accountId,
          partyId: supplierPartyId,
          dealId: dealId,
          amount: PkrAmount.fromRupees(1200000),
          paymentDate: BusinessDate(2026, 10, 27),
          notes: 'Excess supplier payment',
        ),
      );

      final settlement = await projections.getDealSettlement(dealId);
      expect(settlement.supplierPaidAmount.paisa, equals(120000000));
      expect(settlement.supplierRemainingBalance.paisa, equals(0));
      expect(settlement.supplierPaymentStatus, equals(DealPaymentStatus.paid));
    });

    test('customer collection transitions: unpaid -> partial -> paid on finalized sale', () async {
      final now = DateTime(2026, 10, 27);

      // Seed finalized sale of Rs. 1,500,000
      await db
          .into(db.sales)
          .insert(
            SalesCompanion.insert(
              id: uuidService.generate(),
              dealId: dealId.value,
              customerPartyId: customerPartyId.value,
              saleDate: '2026-10-27',
              soldWeightKg: 40000,
              ratePaisaPerMt: 3750000, // Rs. 37,500 / MT
              totalAmountPaisa: 150000000, // Rs. 1,500,000.00
              paymentStatus: 'unpaid',
              status: 'finalized',
              createdAt: now,
            ),
          );

      // Step 1: Unreferenced customer receipt does NOT touch deal collection status
      await paymentService.postReceivePaymentVoucher(
        draft: ReceivePaymentDraft(
          accountId: accountId,
          partyId: customerPartyId,
          dealId: null, // UNREFERENCED
          amount: PkrAmount.fromRupees(1500000),
          paymentDate: BusinessDate(2026, 10, 27),
          notes: 'Customer general deposit',
        ),
      );

      var settlement = await projections.getDealSettlement(dealId);
      expect(settlement.saleReceivable.paisa, equals(150000000));
      expect(settlement.customerCollectedAmount.paisa, equals(0));
      expect(settlement.customerRemainingBalance.paisa, equals(150000000));
      expect(
        settlement.customerCollectionStatus,
        equals(DealPaymentStatus.unpaid),
      );

      // Step 2: Explicitly linked partial receipt of Rs. 500,000
      await paymentService.postReceivePaymentVoucher(
        draft: ReceivePaymentDraft(
          accountId: accountId,
          partyId: customerPartyId,
          dealId: dealId,
          amount: PkrAmount.fromRupees(500000),
          paymentDate: BusinessDate(2026, 10, 27),
          notes: 'Partial payment on D-DSK-000046',
        ),
      );

      settlement = await projections.getDealSettlement(dealId);
      expect(settlement.customerCollectedAmount.paisa, equals(50000000));
      expect(settlement.customerRemainingBalance.paisa, equals(100000000));
      expect(
        settlement.customerCollectionStatus,
        equals(DealPaymentStatus.partial),
      );

      // Step 3: Explicitly linked remaining receipt of Rs. 1,000,000
      await paymentService.postReceivePaymentVoucher(
        draft: ReceivePaymentDraft(
          accountId: accountId,
          partyId: customerPartyId,
          dealId: dealId,
          amount: PkrAmount.fromRupees(1000000),
          paymentDate: BusinessDate(2026, 10, 27),
          notes: 'Final payment on D-DSK-000046',
        ),
      );

      settlement = await projections.getDealSettlement(dealId);
      expect(settlement.customerCollectedAmount.paisa, equals(150000000));
      expect(settlement.customerRemainingBalance.paisa, equals(0));
      expect(
        settlement.customerCollectionStatus,
        equals(DealPaymentStatus.paid),
      );
    });

    test('CT-039 invariant: customer and supplier payment legs are strictly decoupled', () async {
      final now = DateTime(2026, 10, 27);

      // Seed finalized sale
      await db
          .into(db.sales)
          .insert(
            SalesCompanion.insert(
              id: uuidService.generate(),
              dealId: dealId.value,
              customerPartyId: customerPartyId.value,
              saleDate: '2026-10-27',
              soldWeightKg: 40000,
              ratePaisaPerMt: 3750000,
              totalAmountPaisa: 150000000,
              paymentStatus: 'unpaid',
              status: 'finalized',
              createdAt: now,
            ),
          );

      // Pay supplier in full
      await paymentService.postMakePaymentVoucher(
        draft: MakePaymentDraft(
          accountId: accountId,
          partyId: supplierPartyId,
          dealId: dealId,
          amount: PkrAmount.fromRupees(1000000),
          paymentDate: BusinessDate(2026, 10, 27),
        ),
      );

      final settlement = await projections.getDealSettlement(dealId);
      // Supplier leg is paid
      expect(settlement.supplierPaymentStatus, equals(DealPaymentStatus.paid));
      // Customer leg MUST STILL BE UNPAID (never inferred from supplier)
      expect(
        settlement.customerCollectionStatus,
        equals(DealPaymentStatus.unpaid),
      );
      expect(settlement.customerCollectedAmount.paisa, equals(0));
    });

    test('reversed vouchers are excluded from settlement projection', () async {
      // 1. Post a linked voucher
      final voucher = await paymentService.postMakePaymentVoucher(
        draft: MakePaymentDraft(
          accountId: accountId,
          partyId: supplierPartyId,
          dealId: dealId,
          amount: PkrAmount.fromRupees(1000000),
          paymentDate: BusinessDate(2026, 10, 27),
        ),
      );

      var settlement = await projections.getDealSettlement(dealId);
      expect(settlement.supplierPaymentStatus, equals(DealPaymentStatus.paid));

      // 2. Mark voucher as reversed
      await (db.update(db.paymentVouchers)
            ..where((v) => v.id.equals(voucher.id.value)))
          .write(const PaymentVouchersCompanion(isReversed: Value(true)));

      // 3. Settlement must now reflect unpaid
      settlement = await projections.getDealSettlement(dealId);
      expect(settlement.supplierPaidAmount.paisa, equals(0));
      expect(
        settlement.supplierPaymentStatus,
        equals(DealPaymentStatus.unpaid),
      );
    });

    test(
      'watchDealSettlement emits updates when new linked vouchers are recorded',
      () async {
        final stream = projections.watchDealSettlement(dealId);
        final emitted = <DealSettlementProjection>[];

        final sub = stream.listen((s) => emitted.add(s));

        // Give stream a microtask tick
        await Future<void>.delayed(const Duration(milliseconds: 20));

        // Post linked payment
        await paymentService.postMakePaymentVoucher(
          draft: MakePaymentDraft(
            accountId: accountId,
            partyId: supplierPartyId,
            dealId: dealId,
            amount: PkrAmount.fromRupees(500000),
            paymentDate: BusinessDate(2026, 10, 27),
          ),
        );

        await Future<void>.delayed(const Duration(milliseconds: 50));
        await sub.cancel();

        expect(emitted, isNotEmpty);
        expect(emitted.last.supplierPaidAmount.paisa, equals(50000000));
        expect(
          emitted.last.supplierPaymentStatus,
          equals(DealPaymentStatus.partial),
        );
      },
    );
  });
}
