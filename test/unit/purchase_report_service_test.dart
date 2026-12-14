import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/core/accounting/projections_models.dart';
import 'package:afridicoaldealererp/core/database/app_database.dart'
    hide DealerProfile;
import 'package:afridicoaldealererp/core/identity/identifiers.dart';
import 'package:afridicoaldealererp/core/types/business_date.dart';
import 'package:afridicoaldealererp/core/types/weight_mt.dart';
import 'package:afridicoaldealererp/features/reports/models/purchase_report_models.dart';
import 'package:afridicoaldealererp/features/reports/services/purchase_report_service.dart';
import 'package:afridicoaldealererp/features/settings/models/dealer_profile.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  group('PurchaseReportService Unit Tests (CT-068)', () {
    late AppDatabase db;
    late PurchaseReportService service;

    final deal1Id = DealId('11111111-1111-4111-8111-111111111111');
    final deal2Id = DealId('22222222-2222-4222-8222-222222222222');
    final deal3Id = DealId('33333333-3333-4333-8333-333333333333');
    final draftDealId = DealId('44444444-4444-4444-8444-444444444444');

    final supplier1Id = PartyId('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa');
    final supplier2Id = PartyId('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb');
    final customerId = PartyId('cccccccc-cccc-4ccc-8ccc-cccccccccccc');
    final bankAccountId = AccountId('dddddddd-dddd-4ddd-8ddd-dddddddddddd');
    final truckId = TruckId('eeeeeeee-eeee-4eee-8eee-eeeeeeeeeeee');
    final driverId = DriverId('ffffffff-ffff-4fff-8fff-ffffffffffff');

    setUp(() async {
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
      db = AppDatabase.forTesting(NativeDatabase.memory());
      service = PurchaseReportService(db: db);

      final now = DateTime(2026, 10, 20);

      // Seed Parties
      await db
          .into(db.parties)
          .insert(
            PartiesCompanion.insert(
              id: supplier1Id.value,
              dealerId: 'dealer-1',
              name: 'Balochistan Mines Supplier',
              normalizedName: 'balochistan mines supplier',
              isSupplier: const Value(true),
              createdAt: now,
              updatedAt: now,
            ),
          );

      await db
          .into(db.parties)
          .insert(
            PartiesCompanion.insert(
              id: supplier2Id.value,
              dealerId: 'dealer-1',
              name: 'Khyber Coal Corporation',
              normalizedName: 'khyber coal corporation',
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
              name: 'Fauji Cement Plant',
              normalizedName: 'fauji cement plant',
              isCustomer: const Value(true),
              createdAt: now,
              updatedAt: now,
            ),
          );

      // Seed Bank Account
      await db
          .into(db.bankAccounts)
          .insert(
            BankAccountsCompanion.insert(
              id: bankAccountId.value,
              dealerId: 'dealer-1',
              accountLabel: 'Meezan Bank Ltd',
              accountType: 'BANK',
              bankName: const Value('Meezan Bank'),
              createdAt: now,
            ),
          );

      // Seed Truck & Driver
      await db
          .into(db.trucks)
          .insert(
            TrucksCompanion.insert(
              id: truckId.value,
              plateNumber: 'TK-1188',
              createdAt: now,
            ),
          );

      await db
          .into(db.drivers)
          .insert(
            DriversCompanion.insert(
              id: driverId.value,
              name: 'Naseeb Ullah',
              phone: const Value('0302-9988776'),
              createdAt: now,
            ),
          );

      // Deal 1: Completed Deal (Purchased Oct 5, Sold Oct 12, Supplier Fully Settled via Linked Voucher)
      await db
          .into(db.deals)
          .insert(
            DealsCompanion.insert(
              id: deal1Id.value,
              dealerId: 'dealer-1',
              dealNumber: 'D-DSK-000001',
              devicePrefix: 'DSK',
              localSequence: 1,
              status: 'completed',
              createdAt: DateTime(2026, 10, 5),
              updatedAt: DateTime(2026, 10, 12),
            ),
          );

      await db
          .into(db.purchases)
          .insert(
            PurchasesCompanion.insert(
              id: 'p-1',
              dealId: deal1Id.value,
              supplierPartyId: supplier1Id.value,
              truckId: Value(truckId.value),
              driverId: Value(driverId.value),
              purchaseDate: '2026-10-05',
              purchasedWeightKg: 40000, // 40.00 MT
              ratePaisaPerMt: 2500000, // PKR 25,000/MT
              totalAmountPaisa: 100000000, // PKR 1,000,000
              mineName: const Value('Degari Mine Block 2'),
              status: 'posted',
              createdAt: DateTime(2026, 10, 5),
            ),
          );

      await db
          .into(db.sales)
          .insert(
            SalesCompanion.insert(
              id: 's-1',
              dealId: deal1Id.value,
              customerPartyId: customerId.value,
              saleDate: '2026-10-12',
              soldWeightKg: 40000,
              ratePaisaPerMt: 3200000,
              totalAmountPaisa: 128000000,
              status: 'finalized',
              paymentStatus: 'paid',
              createdAt: DateTime(2026, 10, 12),
            ),
          );

      // Linked supplier payment for Deal 1: Fully settles PKR 1,000,000
      await db
          .into(db.paymentVouchers)
          .insert(
            PaymentVouchersCompanion.insert(
              id: 'pv-1',
              operationId: 'op-pay-1',
              dealerId: 'dealer-1',
              voucherType: 'party_payment_made',
              accountId: bankAccountId.value,
              partyId: Value(supplier1Id.value),
              dealId: Value(deal1Id.value), // Explicitly linked to Deal 1
              amountPaisa: 100000000,
              paymentDate: '2026-10-08',
              createdAt: DateTime(2026, 10, 8),
            ),
          );

      // Deal 2: Pending Sale Deal (Purchased Oct 15, Unsold Virtual Inventory, Direct Landed Freight PKR 120,000, Partially Settled PKR 400,000)
      await db
          .into(db.deals)
          .insert(
            DealsCompanion.insert(
              id: deal2Id.value,
              dealerId: 'dealer-1',
              dealNumber: 'D-DSK-000002',
              devicePrefix: 'DSK',
              localSequence: 2,
              status: 'pending_sale',
              createdAt: DateTime(2026, 10, 15),
              updatedAt: DateTime(2026, 10, 15),
            ),
          );

      await db
          .into(db.purchases)
          .insert(
            PurchasesCompanion.insert(
              id: 'p-2',
              dealId: deal2Id.value,
              supplierPartyId: supplier1Id.value,
              truckId: Value(truckId.value),
              driverId: Value(driverId.value),
              purchaseDate: '2026-10-15',
              purchasedWeightKg: 30000, // 30.00 MT
              ratePaisaPerMt: 2600000, // PKR 26,000/MT
              totalAmountPaisa: 78000000, // PKR 780,000
              mineName: const Value('Sor-Range Mine 9'),
              status: 'posted',
              createdAt: DateTime(2026, 10, 15),
            ),
          );

      // Direct landed expense for Deal 2 (CT-065 freight)
      await db
          .into(db.expenseVouchers)
          .insert(
            ExpenseVouchersCompanion.insert(
              id: 'ev-2',
              operationId: 'op-fr-2',
              dealerId: 'dealer-1',
              accountId: Value(bankAccountId.value),
              totalAmountPaisa: 12000000, // PKR 120,000
              expenseDate: '2026-10-16',
              createdAt: DateTime(2026, 10, 16),
            ),
          );

      await db
          .into(db.expenseLines)
          .insert(
            ExpenseLinesCompanion.insert(
              id: 'el-2',
              expenseVoucherId: 'ev-2',
              category: 'freight',
              dealId: Value(deal2Id.value),
              amountPaisa: 12000000,
            ),
          );

      // Linked supplier payment for Deal 2: Partial settlement PKR 400,000
      await db
          .into(db.paymentVouchers)
          .insert(
            PaymentVouchersCompanion.insert(
              id: 'pv-2',
              operationId: 'op-pay-2',
              dealerId: 'dealer-1',
              voucherType: 'party_payment_made',
              accountId: bankAccountId.value,
              partyId: Value(supplier1Id.value),
              dealId: Value(deal2Id.value), // Explicitly linked to Deal 2
              amountPaisa: 40000000,
              paymentDate: '2026-10-18',
              createdAt: DateTime(2026, 10, 18),
            ),
          );

      // Deal 3: Pending Sale Deal (Purchased Oct 22 from Supplier 2, Unsold, ZERO vouchers linked -> strictly UNPAID)
      await db
          .into(db.deals)
          .insert(
            DealsCompanion.insert(
              id: deal3Id.value,
              dealerId: 'dealer-1',
              dealNumber: 'D-DSK-000003',
              devicePrefix: 'DSK',
              localSequence: 3,
              status: 'pending_sale',
              createdAt: DateTime(2026, 10, 22),
              updatedAt: DateTime(2026, 10, 22),
            ),
          );

      await db
          .into(db.purchases)
          .insert(
            PurchasesCompanion.insert(
              id: 'p-3',
              dealId: deal3Id.value,
              supplierPartyId: supplier2Id.value,
              purchaseDate: '2026-10-22',
              purchasedWeightKg: 25000, // 25.00 MT
              ratePaisaPerMt: 2400000, // PKR 24,000/MT
              totalAmountPaisa: 60000000, // PKR 600,000
              mineName: const Value('Dara Adam Khel Mine'),
              status: 'posted',
              createdAt: DateTime(2026, 10, 22),
            ),
          );

      // Deal 4: Uncommitted Draft Deal (Must be strictly excluded!)
      await db
          .into(db.deals)
          .insert(
            DealsCompanion.insert(
              id: draftDealId.value,
              dealerId: 'dealer-1',
              dealNumber: 'D-DSK-000004',
              devicePrefix: 'DSK',
              localSequence: 4,
              status: 'draft',
              createdAt: DateTime(2026, 10, 25),
              updatedAt: DateTime(2026, 10, 25),
            ),
          );

      await db
          .into(db.purchases)
          .insert(
            PurchasesCompanion.insert(
              id: 'p-4',
              dealId: draftDealId.value,
              supplierPartyId: supplier1Id.value,
              purchaseDate: '2026-10-25',
              purchasedWeightKg: 50000,
              ratePaisaPerMt: 2000000,
              totalAmountPaisa: 100000000,
              status: 'draft',
              createdAt: DateTime(2026, 10, 25),
            ),
          );

      // Unreferenced supplier payment voucher (party_payment_made with dealId == null)
      // PRD / AGENTS.md invariant: unreferenced payment updates party only, never alters deal status!
      await db
          .into(db.paymentVouchers)
          .insert(
            PaymentVouchersCompanion.insert(
              id: 'pv-unref',
              operationId: 'op-pay-unref',
              dealerId: 'dealer-1',
              voucherType: 'party_payment_made',
              accountId: bankAccountId.value,
              partyId: Value(supplier2Id.value),
              dealId: const Value(null), // Unreferenced voucher!
              amountPaisa: 50000000,
              paymentDate: '2026-10-23',
              createdAt: DateTime(2026, 10, 23),
            ),
          );
    });

    tearDown(() async {
      await db.close();
    });

    test(
      'strictly excludes uncommitted draft deals from purchase reporting',
      () async {
        final report = await service.getPurchaseReport(
          const PurchaseReportFilter(),
        );

        // Deals 1, 2, and 3 are committed; Deal 4 is draft
        expect(report.items.length, 3);
        final dealNumbers = report.items.map((i) => i.dealNumber).toList();
        expect(dealNumbers, contains('D-DSK-000001'));
        expect(dealNumbers, contains('D-DSK-000002'));
        expect(dealNumbers, contains('D-DSK-000003'));
        expect(dealNumbers.contains('D-DSK-000004'), isFalse);
      },
    );

    test('no supplier payment inferred: unreferenced vouchers never mark deal as paid (CT-046/FN-04/CT-068)', () async {
      final report = await service.getPurchaseReport(
        const PurchaseReportFilter(),
      );

      // Deal 3 had zero deal-referenced vouchers (even though supplier2 received an unreferenced voucher)
      final item3 = report.items.firstWhere(
        (i) => i.dealNumber == 'D-DSK-000003',
      );
      expect(item3.supplierPaymentStatus, equals(DealPaymentStatus.unpaid));
      expect(item3.supplierPaidAmount.paisa, equals(0));
      expect(item3.supplierRemainingPayable.paisa, equals(60000000));

      // Deal 1 was fully settled via linked voucher
      final item1 = report.items.firstWhere(
        (i) => i.dealNumber == 'D-DSK-000001',
      );
      expect(item1.supplierPaymentStatus, equals(DealPaymentStatus.paid));
      expect(item1.supplierPaidAmount.paisa, equals(100000000));
      expect(item1.supplierRemainingPayable.paisa, equals(0));

      // Deal 2 was partially settled via linked voucher
      final item2 = report.items.firstWhere(
        (i) => i.dealNumber == 'D-DSK-000002',
      );
      expect(item2.supplierPaymentStatus, equals(DealPaymentStatus.partial));
      expect(item2.supplierPaidAmount.paisa, equals(40000000));
      expect(
        item2.supplierRemainingPayable.paisa,
        equals(38000000),
      ); // 780,000 - 400,000
    });

    test('correctly calculates landed costs including capitalized direct expenses (CT-051/CT-065)', () async {
      final report = await service.getPurchaseReport(
        const PurchaseReportFilter(),
      );

      final item2 = report.items.firstWhere(
        (i) => i.dealNumber == 'D-DSK-000002',
      );
      expect(item2.purchaseCost.paisa, equals(78000000)); // PKR 780,000
      expect(
        item2.directExpenses.paisa,
        equals(12000000),
      ); // PKR 120,000 freight
      expect(item2.totalLandedCost.paisa, equals(90000000)); // PKR 900,000
      expect(item2.isPendingSale, isTrue);
    });

    test('accurately aggregates KPI summary metrics', () async {
      final report = await service.getPurchaseReport(
        const PurchaseReportFilter(),
      );
      final summary = report.summary;

      expect(summary.totalPurchasesCount, 3);
      expect(summary.completedCount, 1);
      expect(summary.pendingSaleCount, 2);
      expect(
        summary.totalPurchasedWeight,
        equals(WeightMt.fromMt(95.0)),
      ); // 40 + 30 + 25 MT
      expect(
        summary.totalPurchaseCost.paisa,
        equals(238000000),
      ); // 1,000,000 + 780,000 + 600,000 = 2,380,000
      expect(summary.totalDirectExpenses.paisa, equals(12000000)); // 120,000
      expect(summary.totalLandedCost.paisa, equals(250000000)); // 2,500,000
      expect(
        summary.totalSupplierPaid.paisa,
        equals(140000000),
      ); // 1,000,000 + 400,000 = 1,400,000
      expect(
        summary.totalSupplierRemainingPayable.paisa,
        equals(98000000),
      ); // 380,000 + 600,000 = 980,000
      expect(summary.paidCount, 1);
      expect(summary.partialCount, 1);
      expect(summary.unpaidCount, 1);

      // Weighted average rate = 238,000,000 paisa * 1000 / 95,000 kg = 2505263.15 -> 2,505,263 paisa/MT = ~PKR 25,052.63/MT
      expect(summary.averagePurchaseRate.inRupees, closeTo(25052.63, 0.1));
    });

    test('filters strictly by purchase_date scope (DT-02 invariant)', () async {
      // Filter: Oct 10 to Oct 20
      final dateFiltered = await service.getPurchaseReport(
        PurchaseReportFilter(
          fromDate: BusinessDate(2026, 10, 10),
          toDate: BusinessDate(2026, 10, 20),
        ),
      );

      // Deal 1 (Oct 5) and Deal 3 (Oct 22) excluded; Deal 2 (Oct 15) included
      expect(dateFiltered.items.length, 1);
      expect(dateFiltered.items.first.dealNumber, equals('D-DSK-000002'));
    });

    test('filters by dealStatus (pending_sale vs completed)', () async {
      final pendingReport = await service.getPurchaseReport(
        const PurchaseReportFilter(dealStatus: 'pending_sale'),
      );
      expect(pendingReport.items.length, 2);
      expect(pendingReport.items.every((i) => i.isPendingSale), isTrue);

      final completedReport = await service.getPurchaseReport(
        const PurchaseReportFilter(dealStatus: 'completed'),
      );
      expect(completedReport.items.length, 1);
      expect(completedReport.items.first.dealNumber, equals('D-DSK-000001'));
    });

    test('filters by supplierPartyId', () async {
      final supp2Report = await service.getPurchaseReport(
        PurchaseReportFilter(supplierPartyId: supplier2Id),
      );
      expect(supp2Report.items.length, 1);
      expect(supp2Report.items.first.dealNumber, equals('D-DSK-000003'));
    });

    test('filters by paymentStatus (paid vs unpaid)', () async {
      final paidReport = await service.getPurchaseReport(
        const PurchaseReportFilter(paymentStatus: DealPaymentStatus.paid),
      );
      expect(paidReport.items.length, 1);
      expect(paidReport.items.first.dealNumber, equals('D-DSK-000001'));

      final unpaidReport = await service.getPurchaseReport(
        const PurchaseReportFilter(paymentStatus: DealPaymentStatus.unpaid),
      );
      expect(unpaidReport.items.length, 1);
      expect(unpaidReport.items.first.dealNumber, equals('D-DSK-000003'));
    });

    test('generates valid structured CSV export (pure read)', () async {
      final report = await service.getPurchaseReport(
        const PurchaseReportFilter(),
      );
      final csv = service.generateCsvReport(
        items: report.items,
        summary: report.summary,
      );

      expect(csv, contains('Deal Number,Purchase Date,Status,Supplier Party'));
      expect(
        csv,
        contains(
          'D-DSK-000001,2026-10-05,Completed Deal,Balochistan Mines Supplier',
        ),
      );
      expect(
        csv,
        contains('D-DSK-000002,2026-10-15,Pending Sale (Unsold Inventory)'),
      );
      expect(csv, contains('Degari Mine Block 2'));
      expect(csv, contains('TK-1188'));
      expect(csv, contains('Naseeb Ullah'));
      expect(csv, contains('40.000'));
      expect(csv, contains('1000000'));
      expect(csv, contains('120000')); // Landed direct cost
      expect(
        csv,
        contains('TOTALS (3 Purchases: 2 Pending Sale - 1 Completed)'),
      );
    });

    test(
      'generates valid PDF report bytes with business branding (pure read)',
      () async {
        final report = await service.getPurchaseReport(
          const PurchaseReportFilter(),
        );
        final profile = DealerProfile(
          id: 'dp-1',
          businessName: 'Afridi Coal Traders',
          contactPhone: '0300-1234567',
          address: 'Main RCD Highway, Quetta',
          createdAt: DateTime(2026, 1, 1),
          updatedAt: DateTime(2026, 1, 1),
        );

        final pdfBytes = await service.generatePdfReport(
          items: report.items,
          summary: report.summary,
          profile: profile,
        );

        expect(pdfBytes, isNotEmpty);
        expect(
          pdfBytes.sublist(0, 4),
          equals([0x25, 0x50, 0x44, 0x46]),
        ); // '%PDF'
      },
    );
  });
}
