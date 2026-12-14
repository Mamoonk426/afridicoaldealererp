import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/core/accounting/financial_reversal_service.dart';
import 'package:afridicoaldealererp/core/accounting/period_management_service.dart';
import 'package:afridicoaldealererp/core/accounting/projections_service.dart';
import 'package:afridicoaldealererp/core/database/app_database.dart'
    hide ExpenseLine, ExpenseVoucher, Party, PaymentVoucher;
import 'package:afridicoaldealererp/core/database/unit_of_work.dart';
import 'package:afridicoaldealererp/core/identity/identifiers.dart';
import 'package:afridicoaldealererp/core/identity/uuid_service.dart';
import 'package:afridicoaldealererp/core/types/business_date.dart';
import 'package:afridicoaldealererp/core/types/pkr_amount.dart';
import 'package:afridicoaldealererp/features/expenses/models/expense_category.dart';
import 'package:afridicoaldealererp/features/expenses/models/expense_line_draft.dart';
import 'package:afridicoaldealererp/features/expenses/models/expense_voucher.dart';
import 'package:afridicoaldealererp/features/expenses/models/expense_voucher_draft.dart';
import 'package:afridicoaldealererp/features/expenses/services/expense_service.dart';
import 'package:afridicoaldealererp/features/reports/models/dispatch_report_models.dart';
import 'package:afridicoaldealererp/features/reports/models/pending_sale_report_models.dart';
import 'package:afridicoaldealererp/features/reports/models/purchase_report_models.dart';
import 'package:afridicoaldealererp/features/reports/models/sales_report_models.dart';
import 'package:afridicoaldealererp/features/reports/services/dispatch_report_service.dart';
import 'package:afridicoaldealererp/features/reports/services/pending_sale_report_service.dart';
import 'package:afridicoaldealererp/features/reports/services/purchase_report_service.dart';
import 'package:afridicoaldealererp/features/reports/services/sales_report_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  group('Reversed expense vouchers are excluded from deal cost reports', () {
    late AppDatabase db;
    late UuidService uuidService;
    late PeriodManagementService periodService;
    late UnitOfWork uow;
    late ProjectionsService projections;
    late ExpenseService expenseService;
    late FinancialReversalService reversalService;
    late PurchaseReportService purchaseReportService;
    late PendingSaleReportService pendingSaleReportService;
    late DispatchReportService dispatchReportService;
    late SalesReportService salesReportService;

    const dealerId = '11111111-1111-4111-8111-111111111111';
    final pendingDealId = DealId('22222222-2222-4222-8222-222222222222');
    final completedDealId = DealId('33333333-3333-4333-8333-333333333333');
    final supplierPartyId = PartyId('55555555-5555-4555-8555-555555555555');
    final customerPartyId = PartyId('99999999-9999-4999-8999-999999999999');
    final transporterPartyId = PartyId('66666666-6666-4666-8666-666666666666');

    setUp(() async {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      uuidService = const UuidService();
      periodService = PeriodManagementService(db);
      uow = UnitOfWork(
        db: db,
        uuidService: uuidService,
        periodService: periodService,
      );
      projections = ProjectionsService(db);
      expenseService = ExpenseService(
        db: db,
        unitOfWork: uow,
        uuidService: uuidService,
        projectionsService: projections,
      );
      reversalService = FinancialReversalService(
        db: db,
        unitOfWork: uow,
        uuidService: uuidService,
        periodService: periodService,
        today: () => const BusinessDate(2026, 11, 15),
      );
      purchaseReportService = PurchaseReportService(db: db);
      pendingSaleReportService = PendingSaleReportService(db: db);
      dispatchReportService = DispatchReportService(db: db);
      salesReportService = SalesReportService(db: db);

      final now = DateTime.utc(2026, 10, 1);

      await db
          .into(db.dealerProfiles)
          .insert(
            DealerProfilesCompanion.insert(
              id: dealerId,
              businessName: 'Afridi Coal Traders',
              createdAt: now,
              updatedAt: now,
            ),
          );

      await db
          .into(db.devices)
          .insert(
            DevicesCompanion.insert(
              id: 'cccccccc-cccc-4ccc-8ccc-cccccccccccc',
              deviceUuid: 'dddddddd-dddd-4ddd-8ddd-dddddddddddd',
              devicePrefix: 'DSK',
              createdAt: now,
            ),
          );

      await db
          .into(db.parties)
          .insert(
            PartiesCompanion.insert(
              id: supplierPartyId.value,
              dealerId: dealerId,
              name: 'Quetta Pit Supplier',
              normalizedName: 'quetta pit supplier',
              isSupplier: const Value(true),
              createdAt: now,
              updatedAt: now,
            ),
          );
      await db
          .into(db.parties)
          .insert(
            PartiesCompanion.insert(
              id: customerPartyId.value,
              dealerId: dealerId,
              name: 'Brick Kiln Customer',
              normalizedName: 'brick kiln customer',
              isCustomer: const Value(true),
              createdAt: now,
              updatedAt: now,
            ),
          );
      await db
          .into(db.parties)
          .insert(
            PartiesCompanion.insert(
              id: transporterPartyId.value,
              dealerId: dealerId,
              name: 'Khyber Freight Carriers',
              normalizedName: 'khyber freight carriers',
              isTransporter: const Value(true),
              createdAt: now,
              updatedAt: now,
            ),
          );

      await db
          .into(db.deals)
          .insert(
            DealsCompanion.insert(
              id: pendingDealId.value,
              dealerId: dealerId,
              dealNumber: 'D-DSK-000201',
              devicePrefix: 'DSK',
              localSequence: 201,
              status: 'pending_sale',
              createdAt: now,
              updatedAt: now,
            ),
          );
      await db
          .into(db.purchases)
          .insert(
            PurchasesCompanion.insert(
              id: 'pur-201',
              dealId: pendingDealId.value,
              supplierPartyId: supplierPartyId.value,
              purchaseDate: '2026-10-05',
              purchasedWeightKg: 20000,
              ratePaisaPerMt: 2000000,
              totalAmountPaisa: 40000000,
              status: 'posted',
              createdAt: now,
            ),
          );

      await db
          .into(db.deals)
          .insert(
            DealsCompanion.insert(
              id: completedDealId.value,
              dealerId: dealerId,
              dealNumber: 'D-DSK-000202',
              devicePrefix: 'DSK',
              localSequence: 202,
              status: 'completed',
              createdAt: now,
              updatedAt: now,
            ),
          );
      await db
          .into(db.purchases)
          .insert(
            PurchasesCompanion.insert(
              id: 'pur-202',
              dealId: completedDealId.value,
              supplierPartyId: supplierPartyId.value,
              purchaseDate: '2026-10-05',
              purchasedWeightKg: 20000,
              ratePaisaPerMt: 2000000,
              totalAmountPaisa: 40000000,
              status: 'posted',
              createdAt: now,
            ),
          );
      await db
          .into(db.sales)
          .insert(
            SalesCompanion.insert(
              id: 'sale-202',
              dealId: completedDealId.value,
              customerPartyId: customerPartyId.value,
              saleDate: '2026-10-08',
              soldWeightKg: 20000,
              ratePaisaPerMt: 2600000,
              totalAmountPaisa: 52000000,
              status: 'finalized',
              paymentStatus: 'unpaid',
              createdAt: now,
            ),
          );
    });

    tearDown(() async {
      await db.close();
    });

    Future<ExpenseVoucher> postOnAccountFreight(
      DealId dealId, {
      required int amountPaisa,
      required String biltyNumber,
    }) {
      return expenseService.postDirectExpenseVoucher(
        dealId: dealId,
        draft: ExpenseVoucherDraft(
          payeeId: transporterPartyId,
          expenseDate: const BusinessDate(2026, 10, 10),
          description: 'Freight on account',
          lines: [
            ExpenseLineDraft(
              category: ExpenseCategory.freight,
              amount: PkrAmount.fromPaisa(amountPaisa),
              notes: 'Bilty: $biltyNumber',
            ),
          ],
        ),
      );
    }

    Future<void> reverseVoucher(ExpenseVoucher voucher) async {
      final originalEntry =
          await (db.select(db.journalEntries)
                ..where((e) => e.operationId.equals(voucher.operationId.value)))
              .getSingle();
      await reversalService.reverseAndReissue(
        FinancialReversalRequest(
          originalEntryId: JournalEntryId(originalEntry.id),
          reason: 'Duplicate freight charge entered in error',
        ),
      );
    }

    test(
      'reversed freight is excluded from purchase, pending-sale and dispatch reports',
      () async {
        final voucher = await postOnAccountFreight(
          pendingDealId,
          amountPaisa: 14000000,
          biltyNumber: 'B-88102',
        );

        final purchaseBefore = await purchaseReportService.getPurchaseReport(
          const PurchaseReportFilter(),
        );
        final pendingBefore = await pendingSaleReportService
            .getPendingSaleReport(const PendingSaleReportFilter());
        final dispatchBefore = await dispatchReportService.getDispatchReport(
          const DispatchReportFilter(),
        );

        expect(
          purchaseBefore.items
              .firstWhere((i) => i.dealId == pendingDealId)
              .directExpenses
              .paisa,
          equals(14000000),
        );
        expect(
          pendingBefore.items
              .firstWhere((i) => i.dealId == pendingDealId)
              .directExpenses
              .paisa,
          equals(14000000),
        );
        final dispatchItemBefore = dispatchBefore.items.firstWhere(
          (i) => i.dealId == pendingDealId,
        );
        expect(dispatchItemBefore.totalFreightPaid.paisa, equals(14000000));
        expect(dispatchItemBefore.freightVoucherCount, equals(1));
        expect(dispatchItemBefore.biltyNumbers, contains('B-88102'));

        await reverseVoucher(voucher);

        final purchaseAfter = await purchaseReportService.getPurchaseReport(
          const PurchaseReportFilter(),
        );
        final pendingAfter = await pendingSaleReportService
            .getPendingSaleReport(const PendingSaleReportFilter());
        final dispatchAfter = await dispatchReportService.getDispatchReport(
          const DispatchReportFilter(),
        );

        expect(
          purchaseAfter.items
              .firstWhere((i) => i.dealId == pendingDealId)
              .directExpenses
              .paisa,
          equals(0),
        );
        expect(
          pendingAfter.items
              .firstWhere((i) => i.dealId == pendingDealId)
              .directExpenses
              .paisa,
          equals(0),
        );
        final dispatchItemAfter = dispatchAfter.items.firstWhere(
          (i) => i.dealId == pendingDealId,
        );
        expect(dispatchItemAfter.totalFreightPaid.paisa, equals(0));
        expect(dispatchItemAfter.freightVoucherCount, equals(0));
        expect(dispatchItemAfter.biltyNumbers, isEmpty);
      },
    );

    test('active on-account (pay-later) freight is still counted', () async {
      await postOnAccountFreight(
        pendingDealId,
        amountPaisa: 14000000,
        biltyNumber: 'B-88102',
      );

      final purchase = await purchaseReportService.getPurchaseReport(
        const PurchaseReportFilter(),
      );
      final pending = await pendingSaleReportService.getPendingSaleReport(
        const PendingSaleReportFilter(),
      );
      final dispatch = await dispatchReportService.getDispatchReport(
        const DispatchReportFilter(),
      );

      expect(
        purchase.items
            .firstWhere((i) => i.dealId == pendingDealId)
            .directExpenses
            .paisa,
        equals(14000000),
      );
      expect(
        pending.items
            .firstWhere((i) => i.dealId == pendingDealId)
            .directExpenses
            .paisa,
        equals(14000000),
      );
      expect(
        dispatch.items
            .firstWhere((i) => i.dealId == pendingDealId)
            .totalFreightPaid
            .paisa,
        equals(14000000),
      );
    });

    test(
      'purchase landed cost, sales landed COGS and deal projection stay consistent before and after reversal',
      () async {
        final voucher = await postOnAccountFreight(
          completedDealId,
          amountPaisa: 4000000,
          biltyNumber: 'C-4411',
        );

        Future<void> expectConsistentLandedCost(int directPaisa) async {
          final purchase = await purchaseReportService.getPurchaseReport(
            const PurchaseReportFilter(),
          );
          final sales = await salesReportService.getSalesReport(
            const SalesReportFilter(),
          );
          final projection = await projections.getDealProfitability(
            completedDealId,
          );

          final purchaseItem = purchase.items.firstWhere(
            (i) => i.dealId == completedDealId,
          );
          final salesItem = sales.items.firstWhere(
            (i) => i.dealId == completedDealId,
          );

          expect(purchaseItem.directExpenses.paisa, equals(directPaisa));
          expect(salesItem.directExpenses.paisa, equals(directPaisa));
          expect(projection.directExpenses.paisa, equals(directPaisa));
          expect(
            purchaseItem.totalLandedCost.paisa,
            equals(salesItem.landedCogs.paisa),
          );
          expect(
            salesItem.landedCogs.paisa,
            equals(projection.totalLandedCogs.paisa),
          );
        }

        await expectConsistentLandedCost(4000000);
        await reverseVoucher(voucher);
        await expectConsistentLandedCost(0);
      },
    );
  });
}
