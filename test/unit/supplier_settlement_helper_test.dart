import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/core/accounting/journal_draft.dart';
import 'package:afridicoaldealererp/core/accounting/projections_models.dart';
import 'package:afridicoaldealererp/core/accounting/projections_service.dart';
import 'package:afridicoaldealererp/core/accounting/supplier_settlement_helper.dart';
import 'package:afridicoaldealererp/core/database/app_database.dart';
import 'package:afridicoaldealererp/core/database/unit_of_work.dart';
import 'package:afridicoaldealererp/core/identity/identifiers.dart';
import 'package:afridicoaldealererp/core/identity/uuid_service.dart';
import 'package:afridicoaldealererp/core/types/business_date.dart';
import 'package:afridicoaldealererp/core/types/pkr_amount.dart';
import 'package:afridicoaldealererp/features/deals/models/deal_status.dart';
import 'package:afridicoaldealererp/features/payments/models/make_payment_draft.dart';
import 'package:afridicoaldealererp/features/payments/services/payment_service.dart';
import 'package:afridicoaldealererp/features/reports/models/pending_sale_report_models.dart';
import 'package:afridicoaldealererp/features/reports/models/purchase_report_models.dart';
import 'package:afridicoaldealererp/features/reports/services/pending_sale_report_service.dart';
import 'package:afridicoaldealererp/features/reports/services/purchase_report_service.dart';

void main() {
  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  group('Shared supplier-settlement aggregation', () {
    late AppDatabase db;
    late UuidService uuidService;
    late UnitOfWork uow;
    late ProjectionsService projections;
    late PurchaseReportService purchaseReports;
    late PendingSaleReportService pendingSaleReports;
    late PaymentService paymentService;

    const dealerId = '11111111-1111-4111-8111-111111111111';
    final accountId = AccountId('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa');
    final supplierId = PartyId('22222222-2222-4222-8222-222222222222');
    final transporterId = PartyId('33333333-3333-4333-8333-333333333333');
    final serviceProviderId = PartyId('44444444-4444-4444-8444-444444444444');
    final dualRolePartyId = PartyId('55555555-5555-4555-8555-555555555555');

    final dealId = DealId('66666666-6666-4666-8666-666666666666');
    final dualDealId = DealId('77777777-7777-4777-8777-777777777777');

    setUp(() async {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      uuidService = const UuidService();
      uow = UnitOfWork(db: db, uuidService: uuidService);
      projections = ProjectionsService(db);
      purchaseReports = PurchaseReportService(db: db);
      pendingSaleReports = PendingSaleReportService(db: db);
      paymentService = PaymentService(
        db: db,
        unitOfWork: uow,
        uuidService: uuidService,
        projectionsService: projections,
      );

      final now = DateTime.utc(2026, 10, 1);
      await db
          .into(db.bankAccounts)
          .insert(
            BankAccountsCompanion.insert(
              id: accountId.value,
              dealerId: dealerId,
              accountType: 'BANK',
              accountLabel: 'Meezan Bank',
              createdAt: now,
            ),
          );

      // Fund account with 5,000,000 PKR
      await uow.executeCommand<void>(
        operationId: uuidService.generateOperationId(),
        aggregateType: 'account',
        aggregateId: accountId.value,
        eventType: 'OPENING_BALANCE_ACCOUNT',
        accountingDate: const BusinessDate(2026, 10, 1),
        journalEntry: JournalEntryDraft(
          memo: 'Opening funds',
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
        payload: const {},
        action: (_) async {},
      );

      for (final p in [
        PartiesCompanion.insert(
          id: supplierId.value,
          dealerId: dealerId,
          name: 'Quetta Pit Supplier',
          normalizedName: 'quetta pit supplier',
          isSupplier: const Value(true),
          createdAt: now,
          updatedAt: now,
        ),
        PartiesCompanion.insert(
          id: transporterId.value,
          dealerId: dealerId,
          name: 'Khyber Freight',
          normalizedName: 'khyber freight',
          isTransporter: const Value(true),
          createdAt: now,
          updatedAt: now,
        ),
        PartiesCompanion.insert(
          id: serviceProviderId.value,
          dealerId: dealerId,
          name: 'Yard Loading Service',
          normalizedName: 'yard loading service',
          isServiceProvider: const Value(true),
          createdAt: now,
          updatedAt: now,
        ),
        PartiesCompanion.insert(
          id: dualRolePartyId.value,
          dealerId: dealerId,
          name: 'Dual Supplier & Transport Co',
          normalizedName: 'dual supplier transport co',
          isSupplier: const Value(true),
          isTransporter: const Value(true),
          createdAt: now,
          updatedAt: now,
        ),
      ]) {
        await db.into(db.parties).insert(p);
      }

      // Deal 1: pending_sale, 100,000 PKR purchase from supplierId
      await db
          .into(db.deals)
          .insert(
            DealsCompanion.insert(
              id: dealId.value,
              dealerId: dealerId,
              dealNumber: 'D-DSK-000201',
              devicePrefix: 'DSK',
              localSequence: 201,
              status: DealStatus.pendingSale.dbValue,
              createdAt: now,
              updatedAt: now,
            ),
          );
      await db
          .into(db.purchases)
          .insert(
            PurchasesCompanion.insert(
              id: 'pur-201',
              dealId: dealId.value,
              supplierPartyId: supplierId.value,
              purchaseDate: '2026-10-05',
              purchasedWeightKg: 10000,
              ratePaisaPerMt: 1000000,
              totalAmountPaisa: 10000000, // 100,000 PKR
              status: 'posted',
              createdAt: now,
            ),
          );

      // Deal 2: pending_sale, 200,000 PKR purchase from dualRolePartyId
      await db
          .into(db.deals)
          .insert(
            DealsCompanion.insert(
              id: dualDealId.value,
              dealerId: dealerId,
              dealNumber: 'D-DSK-000202',
              devicePrefix: 'DSK',
              localSequence: 202,
              status: DealStatus.pendingSale.dbValue,
              createdAt: now,
              updatedAt: now,
            ),
          );
      await db
          .into(db.purchases)
          .insert(
            PurchasesCompanion.insert(
              id: 'pur-202',
              dealId: dualDealId.value,
              supplierPartyId: dualRolePartyId.value,
              purchaseDate: '2026-10-06',
              purchasedWeightKg: 20000,
              ratePaisaPerMt: 1000000,
              totalAmountPaisa: 20000000, // 200,000 PKR
              status: 'posted',
              createdAt: now,
            ),
          );
    });

    tearDown(() async {
      await db.close();
    });

    Future<void> assertAllThreeMatch(
      DealId targetDealId, {
      required int expectedPaidPaisa,
      required DealPaymentStatus expectedStatus,
      required int expectedRemainingPaisa,
    }) async {
      final settlement = await projections.getDealSettlement(targetDealId);
      final purchaseReport = await purchaseReports.getPurchaseReport(
        const PurchaseReportFilter(),
      );
      final pendingReport = await pendingSaleReports.getPendingSaleReport(
        const PendingSaleReportFilter(),
      );

      final purchaseItem = purchaseReport.items.singleWhere(
        (item) => item.dealId == targetDealId,
      );
      final pendingItem = pendingReport.items.singleWhere(
        (item) => item.dealId == targetDealId,
      );

      expect(settlement.supplierPaidAmount.paisa, expectedPaidPaisa);
      expect(purchaseItem.supplierPaidAmount.paisa, expectedPaidPaisa);
      expect(pendingItem.supplierPaidAmount.paisa, expectedPaidPaisa);

      expect(settlement.supplierPaymentStatus, expectedStatus);
      expect(purchaseItem.supplierPaymentStatus, expectedStatus);
      expect(pendingItem.supplierPaymentStatus, expectedStatus);

      expect(settlement.supplierRemainingBalance.paisa, expectedRemainingPaisa);
      expect(
        purchaseItem.supplierRemainingPayable.paisa,
        expectedRemainingPaisa,
      );
      expect(
        pendingItem.supplierRemainingPayable.paisa,
        expectedRemainingPaisa,
      );
    }

    test(
      'counts only unreversed supplier payments with dealId across all three queries; excludes transporter, service provider, null dealId, and reversed vouchers',
      () async {
        // 1. Payment to transporter carrying dealId -> MUST BE EXCLUDED
        await paymentService.postMakePaymentVoucher(
          draft: MakePaymentDraft(
            accountId: accountId,
            partyId: transporterId,
            dealId: dealId,
            amount: PkrAmount.fromRupees(50000),
            paymentDate: const BusinessDate(2026, 10, 8),
          ),
        );

        // 2. Payment to service provider carrying dealId -> MUST BE EXCLUDED
        await paymentService.postMakePaymentVoucher(
          draft: MakePaymentDraft(
            accountId: accountId,
            partyId: serviceProviderId,
            dealId: dealId,
            amount: PkrAmount.fromRupees(15000),
            paymentDate: const BusinessDate(2026, 10, 8),
          ),
        );

        // 3. Payment to supplier with null dealId -> MUST BE EXCLUDED
        await paymentService.postMakePaymentVoucher(
          draft: MakePaymentDraft(
            accountId: accountId,
            partyId: supplierId,
            dealId: null,
            amount: PkrAmount.fromRupees(30000),
            paymentDate: const BusinessDate(2026, 10, 9),
          ),
        );

        // 4. Reversed payment to supplier with dealId -> MUST BE EXCLUDED
        await db
            .into(db.paymentVouchers)
            .insert(
              PaymentVouchersCompanion.insert(
                id: 'pv-rev-1',
                operationId: 'op-rev-1',
                dealerId: dealerId,
                voucherType: 'party_payment_made',
                accountId: accountId.value,
                partyId: Value(supplierId.value),
                dealId: Value(dealId.value),
                amountPaisa: 4000000,
                paymentDate: '2026-10-09',
                isReversed: const Value(true),
                createdAt: DateTime.utc(2026, 10, 9),
              ),
            );

        // Still 0 paid and unpaid across all three queries!
        await assertAllThreeMatch(
          dealId,
          expectedPaidPaisa: 0,
          expectedStatus: DealPaymentStatus.unpaid,
          expectedRemainingPaisa: 10000000,
        );

        // 5. Partial payment (40,000 PKR) to actual supplier with dealId -> counts
        await paymentService.postMakePaymentVoucher(
          draft: MakePaymentDraft(
            accountId: accountId,
            partyId: supplierId,
            dealId: dealId,
            amount: PkrAmount.fromRupees(40000),
            paymentDate: const BusinessDate(2026, 10, 10),
          ),
        );

        await assertAllThreeMatch(
          dealId,
          expectedPaidPaisa: 4000000,
          expectedStatus: DealPaymentStatus.partial,
          expectedRemainingPaisa: 6000000,
        );

        // 6. Remaining payment (60,000 PKR) to actual supplier with dealId -> full Paid
        await paymentService.postMakePaymentVoucher(
          draft: MakePaymentDraft(
            accountId: accountId,
            partyId: supplierId,
            dealId: dealId,
            amount: PkrAmount.fromRupees(60000),
            paymentDate: const BusinessDate(2026, 10, 11),
          ),
        );

        await assertAllThreeMatch(
          dealId,
          expectedPaidPaisa: 10000000,
          expectedStatus: DealPaymentStatus.paid,
          expectedRemainingPaisa: 0,
        );
      },
    );

    test(
      'dual-role party (both supplier and transporter on a deal) counts when dealId is attached, identical across all three queries',
      () async {
        // Because payment_vouchers carries no purpose discriminator, a payment
        // with dealId to the deal's supplier counts regardless of other party role flags.
        await paymentService.postMakePaymentVoucher(
          draft: MakePaymentDraft(
            accountId: accountId,
            partyId: dualRolePartyId,
            dealId: dualDealId,
            amount: PkrAmount.fromRupees(75000),
            paymentDate: const BusinessDate(2026, 10, 12),
          ),
        );

        await assertAllThreeMatch(
          dualDealId,
          expectedPaidPaisa: 7500000,
          expectedStatus: DealPaymentStatus.partial,
          expectedRemainingPaisa: 12500000,
        );

        final directMap = await getSupplierPaidPaisaByDeal(
          db,
          dealIds: {dualDealId.value},
        );
        expect(directMap[dualDealId.value], 7500000);
      },
    );
  });
}
