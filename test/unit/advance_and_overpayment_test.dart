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
  group('CT-048: Advance and Overpayment Behavior Unit Tests', () {
    late AppDatabase db;
    late UuidService uuidService;
    late UnitOfWork uow;
    late PaymentService paymentService;
    late ProjectionsService projections;

    final accountId = AccountId('11111111-1111-4111-8111-111111111111');
    final supplierId = PartyId('22222222-2222-4222-8222-222222222222');
    final customerId = PartyId('33333333-3333-4333-8333-333333333333');
    final dealId = DealId('44444444-4444-4444-8444-444444444444');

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

      // Seed bank account
      await db
          .into(db.bankAccounts)
          .insert(
            BankAccountsCompanion.insert(
              id: accountId.value,
              dealerId: 'dealer-1',
              accountType: 'BANK',
              accountLabel: 'Meezan Bank Operations',
              bankName: const Value('Meezan Bank'),
              accountNumber: const Value('0101-01020304'),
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
              name: 'Quetta Coal Mines',
              normalizedName: 'quetta coal mines',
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
              name: 'Lucky Cement Plant',
              normalizedName: 'lucky cement plant',
              isCustomer: const Value(true),
              createdAt: now,
              updatedAt: now,
            ),
          );

      // Seed Deal
      await db
          .into(db.deals)
          .insert(
            DealsCompanion.insert(
              id: dealId.value,
              dealerId: 'dealer-1',
              dealNumber: 'D-DSK-000048',
              devicePrefix: 'DSK',
              localSequence: 48,
              status: DealStatus.completed.name,
              createdAt: now,
              updatedAt: now,
            ),
          );

      // Seed purchase of Rs 600,000 for this deal
      await db
          .into(db.purchases)
          .insert(
            PurchasesCompanion.insert(
              id: uuidService.generatePurchaseId().value,
              dealId: dealId.value,
              supplierPartyId: supplierId.value,
              purchaseDate: '2026-10-25',
              purchasedWeightKg: 40000,
              ratePaisaPerMt: 1500000,
              totalAmountPaisa: 60000000, // Rs 600,000
              status: 'confirmed',
              createdAt: now,
            ),
          );

      await uow.executeCommand(
        operationId: uuidService.generateOperationId(),
        aggregateType: 'purchase',
        aggregateId: dealId.value,
        eventType: 'PURCHASE_COMMITTED',
        accountingDate: BusinessDate(2026, 10, 25),
        journalEntry: JournalEntryDraft(
          memo: 'Purchase coal deal D-DSK-000048',
          lines: [
            JournalLineDraft.debit(
              accountType: AccountType.asset,
              amount: PkrAmount.fromRupees(600000),
            ),
            JournalLineDraft.credit(
              partyId: supplierId,
              accountType: AccountType.liability,
              amount: PkrAmount.fromRupees(600000),
            ),
          ],
        ),
        payload: {},
        action: (_) async {},
      );

      // Seed finalized sale of Rs 1,000,000 for this deal
      await db
          .into(db.sales)
          .insert(
            SalesCompanion.insert(
              id: uuidService.generateSaleId().value,
              dealId: dealId.value,
              customerPartyId: customerId.value,
              saleDate: '2026-10-25',
              soldWeightKg: 40000,
              ratePaisaPerMt: 2500000,
              totalAmountPaisa: 100000000, // Rs 1,000,000
              paymentStatus: 'unpaid',
              status: 'finalized',
              createdAt: now,
            ),
          );

      await uow.executeCommand(
        operationId: uuidService.generateOperationId(),
        aggregateType: 'sale',
        aggregateId: dealId.value,
        eventType: 'SALE_FINALIZED',
        accountingDate: BusinessDate(2026, 10, 25),
        journalEntry: JournalEntryDraft(
          memo: 'Finalize sale deal D-DSK-000048',
          lines: [
            JournalLineDraft.debit(
              partyId: customerId,
              accountType: AccountType.asset,
              amount: PkrAmount.fromRupees(1000000),
            ),
            JournalLineDraft.credit(
              accountType: AccountType.revenue,
              amount: PkrAmount.fromRupees(1000000),
            ),
          ],
        ),
        payload: {},
        action: (_) async {},
      );

      // Fund bank account with Rs 1,000,000 opening capital
      await uow.executeCommand(
        operationId: uuidService.generateOperationId(),
        aggregateType: 'account',
        aggregateId: accountId.value,
        eventType: 'OPENING_BALANCE_ACCOUNT',
        accountingDate: BusinessDate(2026, 10, 25),
        journalEntry: JournalEntryDraft(
          memo: 'Capital injection',
          lines: [
            JournalLineDraft.debit(
              accountId: accountId,
              accountType: AccountType.asset,
              amount: PkrAmount.fromRupees(1000000),
            ),
            JournalLineDraft.credit(
              accountType: AccountType.equity,
              amount: PkrAmount.fromRupees(1000000),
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

    test('customer overpayment creates no new sale/revenue, retains full voucher and moves balance to advance payable (FN-08)', () async {
      // Prior count of sales & revenue journals
      final salesCountBefore = (await db.select(db.sales).get()).length;
      final revenueLinesBefore = await (db.select(
        db.journalLines,
      )..where((l) => l.accountType.equals(AccountType.revenue.name))).get();
      final totalRevenuePaisaBefore = revenueLinesBefore.fold<int>(
        0,
        (sum, l) => sum + l.creditPaisa,
      );
      expect(
        totalRevenuePaisaBefore,
        equals(100000000),
      ); // Exactly Rs 1,000,000

      // Customer owes Rs 1,000,000 (+1,000,000)
      expect(
        (await projections.getPartyBalance(customerId)).signedNetBalance.paisa,
        equals(100000000),
      );

      // Customer pays Rs 1,400,000 (overpayment of Rs 400,000)
      final voucher = await paymentService.postReceivePaymentVoucher(
        draft: ReceivePaymentDraft(
          accountId: accountId,
          partyId: customerId,
          dealId: dealId,
          amount: PkrAmount.fromRupees(1400000),
          paymentDate: BusinessDate(2026, 10, 26),
          notes: 'Advance & deal settlement',
        ),
      );

      // 1. Full posted amount is strictly retained (CT-048 acceptance)
      expect(voucher.amount.paisa, equals(140000000));

      // 2. NO new sale or revenue created (CT-048 acceptance)
      final salesCountAfter = (await db.select(db.sales).get()).length;
      expect(salesCountAfter, equals(salesCountBefore));

      final revenueLinesAfter = await (db.select(
        db.journalLines,
      )..where((l) => l.accountType.equals(AccountType.revenue.name))).get();
      final totalRevenuePaisaAfter = revenueLinesAfter.fold<int>(
        0,
        (sum, l) => sum + l.creditPaisa,
      );
      expect(
        totalRevenuePaisaAfter,
        equals(totalRevenuePaisaBefore),
      ); // Unchanged!

      // 3. Bank account increases by the full Rs 1,400,000 (from 1,000,000 to 2,400,000)
      final accountBal = await projections.getAccountBalance(accountId);
      expect(accountBal.currentBalance.paisa, equals(240000000));

      // 4. Signed party balance captures the advance position (-400,000 / dealer owes customer)
      final customerBal = await projections.getPartyBalance(customerId);
      expect(customerBal.signedNetBalance.paisa, equals(-40000000));
      expect(customerBal.isPayable, isTrue); // Dealer holds customer advance

      // 5. Deal settlement projection is marked PAID, remaining balance clamped to 0
      final dealSettlement = await projections.getDealSettlement(dealId);
      expect(
        dealSettlement.customerCollectionStatus,
        equals(DealPaymentStatus.paid),
      );
      expect(dealSettlement.customerCollectedAmount.paisa, equals(140000000));
      expect(dealSettlement.customerRemainingBalance.paisa, equals(0));
    });

    test('pure unreferenced customer advance records advance without affecting deals (FN-04 / FN-08)', () async {
      final unreferencedPartyId = PartyId(
        '99999999-9999-4999-8999-999999999999',
      );
      final now = DateTime(2026, 10, 25);

      await db
          .into(db.parties)
          .insert(
            PartiesCompanion.insert(
              id: unreferencedPartyId.value,
              dealerId: 'dealer-1',
              name: 'Maple Leaf Cement',
              normalizedName: 'maple leaf cement',
              isCustomer: const Value(true),
              createdAt: now,
              updatedAt: now,
            ),
          );

      // Customer starts with 0 balance
      expect(
        (await projections.getPartyBalance(unreferencedPartyId))
            .signedNetBalance
            .paisa,
        equals(0),
      );

      // Customer sends Rs 500,000 deposit before any deal exists
      final voucher = await paymentService.postReceivePaymentVoucher(
        draft: ReceivePaymentDraft(
          accountId: accountId,
          partyId: unreferencedPartyId,
          dealId: null, // UNREFERENCED
          amount: PkrAmount.fromRupees(500000),
          paymentDate: BusinessDate(2026, 10, 26),
          notes: 'Advance deposit for next week loading',
        ),
      );

      expect(voucher.hasDealReference, isFalse);
      expect(voucher.amount.paisa, equals(50000000));

      // Customer balance is now -500,000 (advance position)
      final bal = await projections.getPartyBalance(unreferencedPartyId);
      expect(bal.signedNetBalance.paisa, equals(-50000000));
      expect(bal.isPayable, isTrue);

      // Bank account increased
      expect(
        (await projections.getAccountBalance(accountId)).currentBalance.paisa,
        equals(150000000),
      );
    });

    test('supplier overpayment enforces funds check, retains full amount, and reflects advance receivable (FN-08)', () async {
      // Supplier is owed Rs 600,000 (-60,000,000)
      expect(
        (await projections.getPartyBalance(supplierId)).signedNetBalance.paisa,
        equals(-60000000),
      );

      // Available funds in bank account: Rs 1,000,000
      // Case A: Attempting to pay Rs 1,500,000 (exceeds funds) is strictly blocked by funds check
      expect(
        () => paymentService.postMakePaymentVoucher(
          draft: MakePaymentDraft(
            accountId: accountId,
            partyId: supplierId,
            dealId: dealId,
            amount: PkrAmount.fromRupees(1500000), // Exceeds 1,000,000
            paymentDate: BusinessDate(2026, 10, 26),
          ),
        ),
        throwsA(isA<InsufficientFundsFailure>()),
      );

      // Database untouched after failure
      expect(
        (await projections.getAccountBalance(accountId)).currentBalance.paisa,
        equals(100000000),
      );
      expect(
        (await projections.getPartyBalance(supplierId)).signedNetBalance.paisa,
        equals(-60000000),
      );

      // Case B: Dealer pays Rs 900,000 (Rs 300,000 overpayment, within available Rs 1,000,000)
      final voucher = await paymentService.postMakePaymentVoucher(
        draft: MakePaymentDraft(
          accountId: accountId,
          partyId: supplierId,
          dealId: dealId,
          amount: PkrAmount.fromRupees(900000),
          paymentDate: BusinessDate(2026, 10, 26),
          notes: 'Settlement plus advance booking deposit',
        ),
      );

      // 1. Full posted amount is retained
      expect(voucher.amount.paisa, equals(90000000));

      // 2. Bank funds decreased to Rs 100,000
      expect(
        (await projections.getAccountBalance(accountId)).currentBalance.paisa,
        equals(10000000),
      );

      // 3. Supplier net balance moves from -600,000 to +300,000 (RECEIVABLE advance held with supplier)
      final supplierBal = await projections.getPartyBalance(supplierId);
      expect(supplierBal.signedNetBalance.paisa, equals(30000000));
      expect(supplierBal.isReceivable, isTrue);

      // 4. Deal settlement projection marks supplier status as PAID
      final dealSettlement = await projections.getDealSettlement(dealId);
      expect(
        dealSettlement.supplierPaymentStatus,
        equals(DealPaymentStatus.paid),
      );
      expect(dealSettlement.supplierPaidAmount.paisa, equals(90000000));
      expect(dealSettlement.supplierRemainingBalance.paisa, equals(0));
    });
  });
}
