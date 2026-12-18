import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/core/accounting/financial_reversal_service.dart';
import 'package:afridicoaldealererp/core/accounting/journal_draft.dart';
import 'package:afridicoaldealererp/core/accounting/period_management_service.dart';
import 'package:afridicoaldealererp/core/accounting/projections_service.dart';
import 'package:afridicoaldealererp/core/database/app_database.dart'
    hide Deal, PaymentVoucher;
import 'package:afridicoaldealererp/core/database/unit_of_work.dart';
import 'package:afridicoaldealererp/core/errors/app_failure.dart';
import 'package:afridicoaldealererp/core/identity/identifiers.dart';
import 'package:afridicoaldealererp/core/identity/uuid_service.dart';
import 'package:afridicoaldealererp/core/types/business_date.dart';
import 'package:afridicoaldealererp/core/types/pkr_amount.dart';
import 'package:afridicoaldealererp/core/types/weight_mt.dart';
import 'package:afridicoaldealererp/features/corrections/models/transaction_correction.dart';
import 'package:afridicoaldealererp/features/corrections/services/transaction_correction_service.dart';
import 'package:afridicoaldealererp/features/deals/services/deal_service.dart';
import 'package:afridicoaldealererp/features/deliveries/services/delivery_service.dart';
import 'package:afridicoaldealererp/features/expenses/services/expense_service.dart';
import 'package:afridicoaldealererp/features/payments/models/make_payment_draft.dart';
import 'package:afridicoaldealererp/features/payments/models/receive_payment_draft.dart';
import 'package:afridicoaldealererp/features/payments/services/payment_service.dart';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  group('Unified transaction correction workflows', () {
    late AppDatabase db;
    late UuidService uuidService;
    late UnitOfWork uow;
    late PeriodManagementService periodService;
    late FinancialReversalService reversalService;
    late DealService dealService;
    late PaymentService paymentService;
    late ExpenseService expenseService;
    late DeliveryService deliveryService;
    late ProjectionsService projections;
    late TransactionCorrectionService correctionService;

    final accountId = AccountId('11111111-1111-4111-8111-111111111111');
    final partyId = PartyId('22222222-2222-4222-8222-222222222222');
    final supplierId = PartyId('33333333-3333-4333-8333-333333333333');
    final customerId = PartyId('44444444-4444-4444-8444-444444444444');
    final dealId = DealId('55555555-5555-4555-8555-555555555555');

    setUp(() async {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      uuidService = const UuidService();
      periodService = PeriodManagementService(db);
      uow = UnitOfWork(
        db: db,
        uuidService: uuidService,
        periodService: periodService,
      );
      reversalService = FinancialReversalService(
        db: db,
        unitOfWork: uow,
        uuidService: uuidService,
        periodService: periodService,
        today: () => const BusinessDate(2026, 11, 2),
      );
      dealService = DealService(
        database: db,
        uuidService: uuidService,
        unitOfWork: uow,
      );
      paymentService = PaymentService(
        db: db,
        unitOfWork: uow,
        uuidService: uuidService,
      );
      expenseService = ExpenseService(
        db: db,
        unitOfWork: uow,
        uuidService: uuidService,
      );
      deliveryService = DeliveryService(
        db: db,
        unitOfWork: uow,
        uuidService: uuidService,
      );
      projections = ProjectionsService(db);
      correctionService = TransactionCorrectionService(
        db,
        reversalService,
        dealService,
        paymentService,
        expenseService,
        deliveryService,
        uuidService,
      );

      final now = DateTime(2026, 10, 25);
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
      await db
          .into(db.parties)
          .insert(
            PartiesCompanion.insert(
              id: partyId.value,
              dealerId: 'dealer-1',
              name: 'Lucky Cement Industries',
              normalizedName: 'lucky cement industries',
              isCustomer: const Value(true),
              isSupplier: const Value(true),
              createdAt: now,
              updatedAt: now,
            ),
          );
      await db
          .into(db.parties)
          .insert(
            PartiesCompanion.insert(
              id: supplierId.value,
              dealerId: 'dealer-1',
              name: 'Balochistan Mines Corp',
              normalizedName: 'balochistan mines corp',
              isSupplier: const Value(true),
              createdAt: now,
              updatedAt: now,
            ),
          );
      await db
          .into(db.parties)
          .insert(
            PartiesCompanion.insert(
              id: customerId.value,
              dealerId: 'dealer-1',
              name: 'Attock Cement',
              normalizedName: 'attock cement',
              isCustomer: const Value(true),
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
              dealNumber: 'D-DSK-000001',
              devicePrefix: 'DSK',
              localSequence: 1,
              status: 'completed',
              createdAt: now,
              updatedAt: now,
            ),
          );
    });

    tearDown(() => db.close());

    test('reverses and replaces customer receipt atomically with linked history and correct balances', () async {
      final original = await paymentService.postReceivePaymentVoucher(
        draft: ReceivePaymentDraft(
          accountId: accountId,
          partyId: partyId,
          dealId: dealId,
          amount: PkrAmount.fromRupees(500),
          paymentDate: const BusinessDate(2026, 10, 27),
          notes: 'Original receipt',
        ),
      );

      final preview = await correctionService.previewCorrection(
        originalOperationId: original.operationId.value,
      );
      expect(preview.target.transactionType, 'customer_receipt');
      expect(preview.target.dealId, dealId.value);

      final result = await correctionService.correctTransaction(
        originalOperationId: original.operationId.value,
        reason: 'Receipt amount was entered incorrectly',
        replacement: ReceivePaymentReplacement(
          ReceivePaymentDraft(
            accountId: accountId,
            partyId: partyId,
            dealId: dealId,
            amount: PkrAmount.fromRupees(300),
            paymentDate: const BusinessDate(2026, 10, 28),
            notes: 'Corrected receipt',
          ),
        ),
      );

      final correction = result.correction;
      expect(correction.transactionType, 'customer_receipt');
      expect(correction.originalTransactionId, original.id.value);
      expect(correction.originalOperationId, original.operationId.value);
      expect(correction.reversalJournalEntryId, isNotNull);
      expect(correction.reversalOperationId, isNotNull);
      expect(correction.replacementTransactionId, isNotNull);
      expect(correction.replacementTransactionId, isNot(original.id.value));
      expect(correction.replacementOperationId, isNotNull);
      expect(correction.replacementJournalEntryId, isNotNull);
      expect(correction.reason, 'Receipt amount was entered incorrectly');

      final vouchers = await db.select(db.paymentVouchers).get();
      expect(vouchers, hasLength(2));
      final originalRow = vouchers.singleWhere(
        (row) => row.id == original.id.value,
      );
      expect(originalRow.isReversed, isTrue);
      final replacementRow = vouchers.singleWhere(
        (row) => row.id == correction.replacementTransactionId,
      );
      expect(replacementRow.isReversed, isFalse);
      expect(replacementRow.amountPaisa, 30000);
      expect(replacementRow.operationId, correction.replacementOperationId);

      final entries = await db.select(db.journalEntries).get();
      expect(entries, hasLength(3));
      final originalEntry = entries.singleWhere(
        (entry) => entry.operationId == original.operationId.value,
      );
      final reversalEntry = entries.singleWhere(
        (entry) => entry.reversalOfEntryId == originalEntry.id,
      );
      expect(reversalEntry.id, correction.reversalJournalEntryId);
      expect(
        entries.any(
          (entry) =>
              entry.operationId == correction.replacementOperationId &&
              entry.reversalOfEntryId == null,
        ),
        isTrue,
      );

      final accountBalance = await projections.getAccountBalance(accountId);
      expect(accountBalance.currentBalance.paisa, 30000);
      final partyBalance = await projections.getPartyBalance(partyId);
      expect(partyBalance.signedNetBalance.paisa, -30000);

      final history = await correctionService.getCorrectionHistoryForDeal(
        dealId,
      );
      expect(history, hasLength(1));
      expect(history.single.id, correction.id);

      final syncInfo = await correctionService.getSyncInfo(
        correction.replacementOperationId!,
      );
      expect(syncInfo.state, CorrectionSyncState.pending);

      await expectLater(
        correctionService.correctTransaction(
          originalOperationId: original.operationId.value,
          reason: 'Duplicate correction must be blocked',
          replacement: ReceivePaymentReplacement(
            ReceivePaymentDraft(
              accountId: accountId,
              partyId: partyId,
              amount: PkrAmount.fromRupees(200),
              paymentDate: const BusinessDate(2026, 10, 28),
            ),
          ),
        ),
        throwsA(isA<ValidationFailure>()),
      );

      final corrections = await db.select(db.transactionCorrections).get();
      expect(corrections, hasLength(1));
      final balanceAfterDuplicate = await projections.getAccountBalance(
        accountId,
      );
      expect(balanceAfterDuplicate.currentBalance.paisa, 30000);
    });

    test('rolls back reversal, replacement attempt and history when replacement posting fails', () async {
      await paymentService.postReceivePaymentVoucher(
        draft: ReceivePaymentDraft(
          accountId: accountId,
          partyId: partyId,
          amount: PkrAmount.fromRupees(1000),
          paymentDate: const BusinessDate(2026, 10, 26),
        ),
      );
      final originalPayment = await paymentService.postMakePaymentVoucher(
        draft: MakePaymentDraft(
          accountId: accountId,
          partyId: supplierId,
          amount: PkrAmount.fromRupees(500),
          paymentDate: const BusinessDate(2026, 10, 27),
        ),
      );
      expect(
        (await projections.getAccountBalance(accountId)).currentBalance.paisa,
        50000,
      );
      expect((await db.select(db.journalEntries).get()), hasLength(2));

      await expectLater(
        correctionService.correctTransaction(
          originalOperationId: originalPayment.operationId.value,
          reason: 'Attempt replacement exceeding available funds',
          replacement: MakePaymentReplacement(
            MakePaymentDraft(
              accountId: accountId,
              partyId: supplierId,
              amount: PkrAmount.fromRupees(5000),
              paymentDate: const BusinessDate(2026, 10, 28),
            ),
          ),
        ),
        throwsA(isA<InsufficientFundsFailure>()),
      );

      final paymentRow = await (db.select(
        db.paymentVouchers,
      )..where((row) => row.id.equals(originalPayment.id.value))).getSingle();
      expect(paymentRow.isReversed, isFalse);
      expect(
        (await projections.getAccountBalance(accountId)).currentBalance.paisa,
        50000,
      );
      expect((await db.select(db.journalEntries).get()), hasLength(2));
      expect((await db.select(db.transactionCorrections).get()), isEmpty);
      expect((await db.select(db.paymentVouchers).get()), hasLength(2));
    });

    test(
      'journally reverses a standalone journal-only entry and records history',
      () async {
        final operationId = uuidService.generateOperationId();
        await uow.executeCommand<void>(
          operationId: operationId,
          aggregateType: 'expense',
          aggregateId: 'expense-1',
          eventType: 'EXPENSE_POSTED',
          accountingDate: const BusinessDate(2026, 10, 10),
          journalEntry: JournalEntryDraft(
            memo: 'Standalone journal entry',
            lines: [
              JournalLineDraft.debit(
                accountType: AccountType.expense,
                amount: PkrAmount.fromRupees(1000),
              ),
              JournalLineDraft.credit(
                accountType: AccountType.asset,
                amount: PkrAmount.fromRupees(1000),
              ),
            ],
          ),
          payload: const {},
          action: (_) async {},
        );

        final result = await correctionService.correctTransaction(
          originalOperationId: operationId.value,
          reason: 'Standalone entry reversed in error',
        );

        expect(result.correction.transactionType, 'journal_entry');
        expect(result.correction.hasReplacement, isFalse);
        expect(result.correction.reversalOperationId, isNotNull);
        expect((await db.select(db.journalEntries).get()), hasLength(2));
        expect(
          (await db.select(db.transactionCorrections).get()),
          hasLength(1),
        );
      },
    );

    test('sale correction with changed weight appends a delivery and reposts sale once', () async {
      await db
          .into(db.deals)
          .insert(
            DealsCompanion.insert(
              id: '66666666-6666-4666-8666-666666666666',
              dealerId: 'dealer-1',
              dealNumber: 'D-DSK-000002',
              devicePrefix: 'DSK',
              localSequence: 2,
              status: 'draft',
              createdAt: DateTime(2026, 10, 25),
              updatedAt: DateTime(2026, 10, 25),
            ),
          );
      final saleDealId = DealId('66666666-6666-4666-8666-666666666666');
      await dealService.recordPurchase(
        dealId: saleDealId,
        supplierPartyId: supplierId,
        purchaseDate: const BusinessDate(2026, 10, 25),
        purchasedWeight: WeightMt.fromMt(20),
        ratePaisaPerMt: 3500000,
      );
      await dealService.confirmPurchasePosting(dealId: saleDealId);
      final originalSale = await dealService.finalizeSalePosting(
        dealId: saleDealId,
        customerPartyId: customerId,
        saleDate: const BusinessDate(2026, 10, 26),
        soldWeight: WeightMt.fromMt(20),
        ratePaisaPerMt: 4000000,
      );
      final originalSaleRow =
          await (db.select(db.sales)
                ..where((row) => row.id.equals(originalSale.sale!.id.value)))
              .getSingle();
      final originalOperationId = originalSaleRow.operationId!;

      final result = await correctionService.correctTransaction(
        originalOperationId: originalOperationId,
        reason: 'Sold weight was corrected after re-weighment',
        replacement: SaleReplacement(
          customerPartyId: customerId,
          saleDate: const BusinessDate(2026, 10, 27),
          soldWeight: WeightMt.fromMt(18),
          ratePaisaPerMt: 4000000,
        ),
      );

      expect(result.correction.transactionType, 'sale');
      expect(result.correction.relatedDealId, saleDealId.value);
      expect(result.correction.replacementTransactionId, isNotNull);
      expect(
        result.correction.replacementTransactionId,
        isNot(originalSale.sale!.id.value),
      );

      final saleRows = await (db.select(
        db.sales,
      )..where((row) => row.dealId.equals(saleDealId.value))).get();
      expect(saleRows, hasLength(2));
      final oldSale = saleRows.singleWhere(
        (row) => row.id == originalSale.sale!.id.value,
      );
      expect(oldSale.status, 'reversed');
      expect(oldSale.totalAmountPaisa, 80000000);
      final newSale = saleRows.singleWhere((row) => row.status == 'finalized');
      expect(newSale.id, result.correction.replacementTransactionId);
      expect(newSale.totalAmountPaisa, 72000000);

      final deliveries = await (db.select(
        db.deliveries,
      )..where((row) => row.dealId.equals(saleDealId.value))).get();
      expect(deliveries, hasLength(2));
      expect(deliveries.any((row) => row.deliveredWeightKg == 20000), isTrue);
      expect(deliveries.any((row) => row.deliveredWeightKg == 18000), isTrue);
      final latest = await deliveryService.getDeliveryForDeal(saleDealId);
      expect(latest?.deliveredWeight.inKg, 18000);

      final history = await correctionService.getCorrectionHistoryForDeal(
        saleDealId,
      );
      expect(history, hasLength(1));
      expect(history.single.id, result.correction.id);
    });
  });
}
