import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/core/accounting/journal_draft.dart';
import 'package:afridicoaldealererp/core/accounting/projections_models.dart';
import 'package:afridicoaldealererp/core/accounting/projections_service.dart';
import 'package:afridicoaldealererp/core/database/app_database.dart';
import 'package:afridicoaldealererp/core/database/unit_of_work.dart';
import 'package:afridicoaldealererp/core/errors/app_failure.dart';
import 'package:afridicoaldealererp/core/identity/identifiers.dart';
import 'package:afridicoaldealererp/core/identity/uuid_service.dart';
import 'package:afridicoaldealererp/core/types/business_date.dart';
import 'package:afridicoaldealererp/core/types/pkr_amount.dart';
import 'package:afridicoaldealererp/features/deals/models/deal_status.dart';
import 'package:afridicoaldealererp/features/payments/models/make_payment_draft.dart';
import 'package:afridicoaldealererp/features/payments/models/receive_payment_draft.dart';
import 'package:afridicoaldealererp/features/payments/services/payment_service.dart';

void main() {
  group('CT-047: Sequential Multi-Account Payments Unit Tests', () {
    late AppDatabase db;
    late UuidService uuidService;
    late UnitOfWork uow;
    late PaymentService paymentService;
    late ProjectionsService projections;

    final accountA = AccountId(
      '11111111-1111-4111-8111-111111111111',
    ); // Meezan Bank
    final accountB = AccountId(
      '22222222-2222-4222-8222-222222222222',
    ); // Cash in Hand
    final supplierId = PartyId('33333333-3333-4333-8333-333333333333');
    final customerId = PartyId('44444444-4444-4444-8444-444444444444');
    final deal1Id = DealId('55555555-5555-4555-8555-555555555555');
    final deal2Id = DealId('66666666-6666-4666-8666-666666666666');

    setUp(() async {
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
      db = AppDatabase.forTesting(NativeDatabase.memory());
      uuidService = const UuidService();
      uow = UnitOfWork(db: db, uuidService: uuidService);
      projections = ProjectionsService(db);
      paymentService = PaymentService(
        db: db,
        unitOfWork: uow,
        uuidService: uuidService,
        projectionsService: projections,
      );

      final now = DateTime(2026, 10, 25);

      // Seed bank account A (Meezan Bank)
      await db
          .into(db.bankAccounts)
          .insert(
            BankAccountsCompanion.insert(
              id: accountA.value,
              dealerId: 'dealer-1',
              accountType: 'BANK',
              accountLabel: 'Meezan Bank Operations',
              bankName: const Value('Meezan Bank'),
              accountNumber: const Value('0101-01020304'),
              createdAt: now,
            ),
          );

      // Seed cash account B (Cash in Hand)
      await db
          .into(db.bankAccounts)
          .insert(
            BankAccountsCompanion.insert(
              id: accountB.value,
              dealerId: 'dealer-1',
              accountType: 'CASH',
              accountLabel: 'Cash in Hand (Safe)',
              createdAt: now,
            ),
          );

      // Seed supplier party
      await db
          .into(db.parties)
          .insert(
            PartiesCompanion.insert(
              id: supplierId.value,
              dealerId: 'dealer-1',
              name: 'Balochistan Mining Corp',
              normalizedName: 'balochistan mining corp',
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
              id: customerId.value,
              dealerId: 'dealer-1',
              name: 'Fauji Cement Limited',
              normalizedName: 'fauji cement limited',
              isCustomer: const Value(true),
              createdAt: now,
              updatedAt: now,
            ),
          );

      // Seed Deal 1 (Purchase committed)
      await db
          .into(db.deals)
          .insert(
            DealsCompanion.insert(
              id: deal1Id.value,
              dealerId: 'dealer-1',
              dealNumber: 'D-DSK-000001',
              devicePrefix: 'DSK',
              localSequence: 1,
              status: DealStatus.pendingSale.name,
              createdAt: now,
              updatedAt: now,
            ),
          );

      // Seed Deal 1 Purchase record: Total Rs 1,000,000 (40 MT @ 25,000)
      await db
          .into(db.purchases)
          .insert(
            PurchasesCompanion.insert(
              id: uuidService.generatePurchaseId().value,
              dealId: deal1Id.value,
              supplierPartyId: supplierId.value,
              purchaseDate: '2026-10-25',
              purchasedWeightKg: 40000,
              ratePaisaPerMt: 2500000,
              totalAmountPaisa: 100000000, // Rs 1,000,000
              status: 'confirmed',
              createdAt: now,
            ),
          );

      // Post purchase journal for Deal 1: Dr. Inventory Rs 1,000,000, Cr. Supplier Rs 1,000,000
      await uow.executeCommand(
        operationId: uuidService.generateOperationId(),
        aggregateType: 'purchase',
        aggregateId: deal1Id.value,
        eventType: 'PURCHASE_COMMITTED',
        accountingDate: BusinessDate(2026, 10, 25),
        journalEntry: JournalEntryDraft(
          memo: 'Purchase coal deal D-DSK-000001',
          lines: [
            JournalLineDraft.debit(
              accountType: AccountType.asset,
              amount: PkrAmount.fromRupees(1000000),
            ),
            JournalLineDraft.credit(
              partyId: supplierId,
              accountType: AccountType.liability,
              amount: PkrAmount.fromRupees(1000000),
            ),
          ],
        ),
        payload: {},
        action: (_) async {},
      );

      // Seed Deal 2 (Finalized sale)
      await db
          .into(db.deals)
          .insert(
            DealsCompanion.insert(
              id: deal2Id.value,
              dealerId: 'dealer-1',
              dealNumber: 'D-DSK-000002',
              devicePrefix: 'DSK',
              localSequence: 2,
              status: DealStatus.completed.name,
              createdAt: now,
              updatedAt: now,
            ),
          );

      // Seed Deal 2 Sale record: Total Rs 1,500,000 (40 MT @ 37,500)
      await db
          .into(db.sales)
          .insert(
            SalesCompanion.insert(
              id: uuidService.generateSaleId().value,
              dealId: deal2Id.value,
              customerPartyId: customerId.value,
              saleDate: '2026-10-25',
              soldWeightKg: 40000,
              ratePaisaPerMt: 3750000,
              totalAmountPaisa: 150000000, // Rs 1,500,000
              paymentStatus: 'unpaid',
              status: 'finalized',
              createdAt: now,
            ),
          );

      // Post sale journal for Deal 2: Dr. Customer Receivable Rs 1,500,000, Cr. Sale Revenue Rs 1,500,000
      await uow.executeCommand(
        operationId: uuidService.generateOperationId(),
        aggregateType: 'sale',
        aggregateId: deal2Id.value,
        eventType: 'SALE_FINALIZED',
        accountingDate: BusinessDate(2026, 10, 25),
        journalEntry: JournalEntryDraft(
          memo: 'Finalize sale deal D-DSK-000002',
          lines: [
            JournalLineDraft.debit(
              partyId: customerId,
              accountType: AccountType.asset,
              amount: PkrAmount.fromRupees(1500000),
            ),
            JournalLineDraft.credit(
              accountType: AccountType.revenue,
              amount: PkrAmount.fromRupees(1500000),
            ),
          ],
        ),
        payload: {},
        action: (_) async {},
      );

      // Inject opening capital into Account A (Rs 700,000) and Account B (Rs 500,000)
      await uow.executeCommand(
        operationId: uuidService.generateOperationId(),
        aggregateType: 'account',
        aggregateId: accountA.value,
        eventType: 'OPENING_BALANCE_ACCOUNT',
        accountingDate: BusinessDate(2026, 10, 25),
        journalEntry: JournalEntryDraft(
          memo: 'Capital injection Account A & B',
          lines: [
            JournalLineDraft.debit(
              accountId: accountA,
              accountType: AccountType.asset,
              amount: PkrAmount.fromRupees(700000), // Rs 700,000
            ),
            JournalLineDraft.debit(
              accountId: accountB,
              accountType: AccountType.asset,
              amount: PkrAmount.fromRupees(500000), // Rs 500,000
            ),
            JournalLineDraft.credit(
              accountType: AccountType.equity,
              amount: PkrAmount.fromRupees(1200000),
            ),
          ],
        ),
        payload: {},
        action: (_) async {},
      );
    });

    tearDown(() async {
      await db.close();
    });

    test('sequential payments from two distinct accounts settle supplier deal (FN-07)', () async {
      // Baseline verification:
      // Account A = 700,000; Account B = 500,000; Supplier balance = -1,000,000 (Payable)
      expect(
        (await projections.getAccountBalance(accountA)).currentBalance.paisa,
        equals(70000000),
      );
      expect(
        (await projections.getAccountBalance(accountB)).currentBalance.paisa,
        equals(50000000),
      );
      expect(
        (await projections.getPartyBalance(supplierId)).signedNetBalance.paisa,
        equals(-100000000),
      );

      // Initial deal settlement projection: UNPAID
      var dealSettlement = await projections.getDealSettlement(deal1Id);
      expect(
        dealSettlement.supplierPaymentStatus,
        equals(DealPaymentStatus.unpaid),
      );
      expect(dealSettlement.supplierPaidAmount.paisa, equals(0));
      expect(dealSettlement.supplierRemainingBalance.paisa, equals(100000000));

      // --- VOUCHER 1: Pay Rs 600,000 from Account A (Meezan Bank) ---
      final voucher1 = await paymentService.postMakePaymentVoucher(
        draft: MakePaymentDraft(
          accountId: accountA,
          partyId: supplierId,
          dealId: deal1Id,
          amount: PkrAmount.fromRupees(600000),
          paymentDate: BusinessDate(2026, 10, 26),
          notes: 'Meezan Bank cheque portion',
        ),
      );

      // Verify Voucher 1 effects:
      expect(voucher1.accountId, equals(accountA));
      expect(voucher1.amount.paisa, equals(60000000));
      // Account A reduced to 100,000
      expect(
        (await projections.getAccountBalance(accountA)).currentBalance.paisa,
        equals(10000000),
      );
      // Account B untouched at 500,000
      expect(
        (await projections.getAccountBalance(accountB)).currentBalance.paisa,
        equals(50000000),
      );
      // Supplier net payable reduced to -400,000
      expect(
        (await projections.getPartyBalance(supplierId)).signedNetBalance.paisa,
        equals(-40000000),
      );
      // Deal settlement projection is now PARTIAL (Rs 600,000 / 1,000,000)
      dealSettlement = await projections.getDealSettlement(deal1Id);
      expect(
        dealSettlement.supplierPaymentStatus,
        equals(DealPaymentStatus.partial),
      );
      expect(dealSettlement.supplierPaidAmount.paisa, equals(60000000));
      expect(dealSettlement.supplierRemainingBalance.paisa, equals(40000000));

      // --- VOUCHER 2: Pay remaining Rs 400,000 from Account B (Cash in Hand) ---
      final voucher2 = await paymentService.postMakePaymentVoucher(
        draft: MakePaymentDraft(
          accountId: accountB,
          partyId: supplierId,
          dealId: deal1Id,
          amount: PkrAmount.fromRupees(400000),
          paymentDate: BusinessDate(2026, 10, 26),
          notes: 'Cash in Hand settlement portion',
        ),
      );

      // Verify Voucher 2 effects:
      expect(voucher2.accountId, equals(accountB));
      expect(voucher2.amount.paisa, equals(40000000));
      // Account A unchanged at 100,000
      expect(
        (await projections.getAccountBalance(accountA)).currentBalance.paisa,
        equals(10000000),
      );
      // Account B reduced to 100,000
      expect(
        (await projections.getAccountBalance(accountB)).currentBalance.paisa,
        equals(10000000),
      );
      // Supplier net balance is now exactly 0 (SETTLED)
      expect(
        (await projections.getPartyBalance(supplierId)).signedNetBalance.paisa,
        equals(0),
      );
      // Deal settlement projection is now PAID (Rs 1,000,000 / 1,000,000)
      dealSettlement = await projections.getDealSettlement(deal1Id);
      expect(
        dealSettlement.supplierPaymentStatus,
        equals(DealPaymentStatus.paid),
      );
      expect(dealSettlement.supplierPaidAmount.paisa, equals(100000000));
      expect(dealSettlement.supplierRemainingBalance.paisa, equals(0));

      // Verify both vouchers exist independently with their own UUIDs and outbox events (FN-07)
      expect(voucher1.id.value, isNot(equals(voucher2.id.value)));
      expect(
        voucher1.operationId.value,
        isNot(equals(voucher2.operationId.value)),
      );

      final vouchersForDeal = await paymentService
          .watchVouchersForDeal(deal1Id)
          .first;
      expect(vouchersForDeal, hasLength(2));
      expect(
        vouchersForDeal.map((v) => v.accountId),
        containsAll([accountA, accountB]),
      );
    });

    test('sequential receipts into two distinct accounts settle customer sale (FN-07)', () async {
      // Customer initially owes Rs 1,500,000 (+150,000,000 paisa)
      expect(
        (await projections.getPartyBalance(customerId)).signedNetBalance.paisa,
        equals(150000000),
      );

      // Initial deal settlement projection: UNPAID
      var dealSettlement = await projections.getDealSettlement(deal2Id);
      expect(
        dealSettlement.customerCollectionStatus,
        equals(DealPaymentStatus.unpaid),
      );
      expect(dealSettlement.customerCollectedAmount.paisa, equals(0));
      expect(dealSettlement.customerRemainingBalance.paisa, equals(150000000));

      // --- RECEIPT 1: Receive Rs 1,000,000 into Account A (Bank transfer) ---
      final receipt1 = await paymentService.postReceivePaymentVoucher(
        draft: ReceivePaymentDraft(
          accountId: accountA,
          partyId: customerId,
          dealId: deal2Id,
          amount: PkrAmount.fromRupees(1000000),
          paymentDate: BusinessDate(2026, 10, 27),
          notes: 'Customer online transfer portion',
        ),
      );

      expect(receipt1.accountId, equals(accountA));
      // Account A increased from 700,000 to 1,700,000
      expect(
        (await projections.getAccountBalance(accountA)).currentBalance.paisa,
        equals(170000000),
      );
      // Customer balance reduced from 1,500,000 to 500,000
      expect(
        (await projections.getPartyBalance(customerId)).signedNetBalance.paisa,
        equals(50000000),
      );
      // Deal settlement projection is now PARTIAL
      dealSettlement = await projections.getDealSettlement(deal2Id);
      expect(
        dealSettlement.customerCollectionStatus,
        equals(DealPaymentStatus.partial),
      );
      expect(dealSettlement.customerCollectedAmount.paisa, equals(100000000));
      expect(dealSettlement.customerRemainingBalance.paisa, equals(50000000));

      // --- RECEIPT 2: Receive remaining Rs 500,000 into Account B (Cash) ---
      final receipt2 = await paymentService.postReceivePaymentVoucher(
        draft: ReceivePaymentDraft(
          accountId: accountB,
          partyId: customerId,
          dealId: deal2Id,
          amount: PkrAmount.fromRupees(500000),
          paymentDate: BusinessDate(2026, 10, 27),
          notes: 'Customer cash collection portion',
        ),
      );

      expect(receipt2.accountId, equals(accountB));
      // Account B increased from 500,000 to 1,000,000
      expect(
        (await projections.getAccountBalance(accountB)).currentBalance.paisa,
        equals(100000000),
      );
      // Customer balance is now exactly 0 (SETTLED)
      expect(
        (await projections.getPartyBalance(customerId)).signedNetBalance.paisa,
        equals(0),
      );
      // Deal settlement projection is now PAID
      dealSettlement = await projections.getDealSettlement(deal2Id);
      expect(
        dealSettlement.customerCollectionStatus,
        equals(DealPaymentStatus.paid),
      );
      expect(dealSettlement.customerCollectedAmount.paisa, equals(150000000));
      expect(dealSettlement.customerRemainingBalance.paisa, equals(0));

      // Both receipts recorded independently
      final receiptsForDeal = await paymentService
          .watchVouchersForDeal(deal2Id)
          .first;
      expect(receiptsForDeal, hasLength(2));
      expect(
        receiptsForDeal.map((r) => r.accountId),
        containsAll([accountA, accountB]),
      );
    });

    test('failure on second voucher leaves first voucher completely valid and isolated', () async {
      // First voucher: Pay Rs 600,000 from Account A (has Rs 700,000) -> succeeds
      await paymentService.postMakePaymentVoucher(
        draft: MakePaymentDraft(
          accountId: accountA,
          partyId: supplierId,
          dealId: deal1Id,
          amount: PkrAmount.fromRupees(600000),
          paymentDate: BusinessDate(2026, 10, 26),
        ),
      );

      // Second voucher: Attempt to pay Rs 600,000 from Account B (only has Rs 500,000) -> fails with InsufficientFunds
      expect(
        () => paymentService.postMakePaymentVoucher(
          draft: MakePaymentDraft(
            accountId: accountB,
            partyId: supplierId,
            dealId: deal1Id,
            amount: PkrAmount.fromRupees(600000),
            paymentDate: BusinessDate(2026, 10, 26),
          ),
        ),
        throwsA(isA<InsufficientFundsFailure>()),
      );

      // Verify state:
      // Voucher 1 is completely intact
      expect(
        (await projections.getAccountBalance(accountA)).currentBalance.paisa,
        equals(10000000),
      );
      expect(
        (await projections.getAccountBalance(accountB)).currentBalance.paisa,
        equals(50000000),
      ); // Account B unaffected
      expect(
        (await projections.getPartyBalance(supplierId)).signedNetBalance.paisa,
        equals(-40000000),
      );
      final dealSettlement = await projections.getDealSettlement(deal1Id);
      expect(
        dealSettlement.supplierPaymentStatus,
        equals(DealPaymentStatus.partial),
      );
      expect(dealSettlement.supplierPaidAmount.paisa, equals(60000000));
    });
  });
}
