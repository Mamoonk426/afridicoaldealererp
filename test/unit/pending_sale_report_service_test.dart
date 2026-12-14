import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/core/accounting/projections_models.dart';
import 'package:afridicoaldealererp/core/database/app_database.dart'
    hide DealerProfile;
import 'package:afridicoaldealererp/core/identity/identifiers.dart';
import 'package:afridicoaldealererp/core/types/business_date.dart';
import 'package:afridicoaldealererp/features/reports/models/pending_sale_report_models.dart';
import 'package:afridicoaldealererp/features/reports/services/pending_sale_report_service.dart';
import 'package:afridicoaldealererp/features/settings/models/dealer_profile.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  group('PendingSaleReportService Unit Tests (CT-070)', () {
    late AppDatabase db;
    late PendingSaleReportService service;

    final deal1Id = DealId('11111111-1111-4111-8111-111111111111');
    final deal2Id = DealId('22222222-2222-4222-8222-222222222222');
    final completedDealId = DealId('33333333-3333-4333-8333-333333333333');
    final draftDealId = DealId('44444444-4444-4444-8444-444444444444');
    final reversedDealId = DealId('55555555-5555-4555-8555-555555555555');

    final supplier1Id = PartyId('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa');
    final supplier2Id = PartyId('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb');
    final customerId = PartyId('cccccccc-cccc-4ccc-8ccc-cccccccccccc');
    final bankAccountId = AccountId('dddddddd-dddd-4ddd-8ddd-dddddddddddd');
    final truckId = TruckId('eeeeeeee-eeee-4eee-8eee-eeeeeeeeeeee');
    final driverId = DriverId('ffffffff-ffff-4fff-8fff-ffffffffffff');

    setUp(() async {
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
      db = AppDatabase.forTesting(NativeDatabase.memory());
      service = PendingSaleReportService(db: db);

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

      // Deal 1: Pending Sale Deal (Purchased 2026-10-05, 40 MT @ PKR 25,000 = PKR 1,000,000)
      // Supplier Fully Paid (1,000,000 PKR via linked voucher)
      await db
          .into(db.deals)
          .insert(
            DealsCompanion.insert(
              id: deal1Id.value,
              dealerId: 'dealer-1',
              dealNumber: 'D-DSK-000001',
              devicePrefix: 'DSK',
              localSequence: 1,
              status: 'pending_sale',
              createdAt: DateTime(2026, 10, 5),
              updatedAt: DateTime(2026, 10, 5),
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
              purchasedWeightKg: 40000,
              ratePaisaPerMt: 2500000, // PKR 25,000/MT
              totalAmountPaisa: 100000000, // PKR 1,000,000
              mineName: const Value('Degari Mine Block 2'),
              status: 'posted',
              createdAt: DateTime(2026, 10, 5),
            ),
          );
      // Linked voucher: Full supplier settlement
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
              dealId: Value(deal1Id.value),
              amountPaisa: 100000000,
              paymentDate: '2026-10-06',
              createdAt: DateTime(2026, 10, 6),
            ),
          );

      // Deal 2: Pending Sale Deal (Purchased 2026-10-15, 30 MT @ PKR 26,000 = PKR 780,000)
      // Direct Landed Freight: PKR 120,000 (12,000,000 paisa)
      // Total Virtual Inventory Basis = 780,000 + 120,000 = PKR 900,000
      // Supplier Partial Paid: PKR 400,000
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
              supplierPartyId: supplier2Id.value,
              purchaseDate: '2026-10-15',
              purchasedWeightKg: 30000,
              ratePaisaPerMt: 2600000,
              totalAmountPaisa: 78000000,
              mineName: const Value('Sor-Range Mine 9'),
              status: 'posted',
              createdAt: DateTime(2026, 10, 15),
            ),
          );
      // Direct expense header & line for Deal 2
      await db
          .into(db.expenseVouchers)
          .insert(
            ExpenseVouchersCompanion.insert(
              id: 'ev-2',
              operationId: 'op-fr-2',
              dealerId: 'dealer-1',
              accountId: Value(bankAccountId.value),
              totalAmountPaisa: 12000000,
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
              amountPaisa: 12000000, // PKR 120,000
            ),
          );
      // Linked voucher: Partial supplier payment
      await db
          .into(db.paymentVouchers)
          .insert(
            PaymentVouchersCompanion.insert(
              id: 'pv-2',
              operationId: 'op-pay-2',
              dealerId: 'dealer-1',
              voucherType: 'party_payment_made',
              accountId: bankAccountId.value,
              partyId: Value(supplier2Id.value),
              dealId: Value(deal2Id.value),
              amountPaisa: 40000000, // PKR 400,000
              paymentDate: '2026-10-17',
              createdAt: DateTime(2026, 10, 17),
            ),
          );

      // Completed Deal: MUST BE EXCLUDED FROM PENDING SALE REPORT
      await db
          .into(db.deals)
          .insert(
            DealsCompanion.insert(
              id: completedDealId.value,
              dealerId: 'dealer-1',
              dealNumber: 'D-DSK-000003',
              devicePrefix: 'DSK',
              localSequence: 3,
              status: 'completed',
              createdAt: DateTime(2026, 10, 1),
              updatedAt: DateTime(2026, 10, 10),
            ),
          );
      await db
          .into(db.purchases)
          .insert(
            PurchasesCompanion.insert(
              id: 'p-3',
              dealId: completedDealId.value,
              supplierPartyId: supplier1Id.value,
              purchaseDate: '2026-10-01',
              purchasedWeightKg: 35000,
              ratePaisaPerMt: 2200000,
              totalAmountPaisa: 77000000,
              status: 'posted',
              createdAt: DateTime(2026, 10, 1),
            ),
          );
      await db
          .into(db.sales)
          .insert(
            SalesCompanion.insert(
              id: 's-3',
              dealId: completedDealId.value,
              customerPartyId: customerId.value,
              saleDate: '2026-10-10',
              soldWeightKg: 35000,
              ratePaisaPerMt: 2800000,
              totalAmountPaisa: 98000000,
              status: 'finalized',
              paymentStatus: 'paid',
              createdAt: DateTime(2026, 10, 10),
            ),
          );

      // Draft Deal: MUST BE EXCLUDED FROM PENDING SALE REPORT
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
              createdAt: DateTime(2026, 10, 18),
              updatedAt: DateTime(2026, 10, 18),
            ),
          );

      // Reversed Deal: MUST BE EXCLUDED FROM PENDING SALE REPORT
      await db
          .into(db.deals)
          .insert(
            DealsCompanion.insert(
              id: reversedDealId.value,
              dealerId: 'dealer-1',
              dealNumber: 'D-DSK-000005',
              devicePrefix: 'DSK',
              localSequence: 5,
              status: 'reversed',
              createdAt: DateTime(2026, 10, 19),
              updatedAt: DateTime(2026, 10, 19),
            ),
          );
    });

    tearDown(() async {
      await db.close();
    });

    test('Strictly includes committed pending_sale deals and excludes completed deals, drafts, and reversals', () async {
      final report = await service.getPendingSaleReport(
        const PendingSaleReportFilter(),
      );

      expect(report.items.length, equals(2));
      final dealNumbers = report.items.map((i) => i.dealNumber).toList();
      expect(dealNumbers, contains('D-DSK-000001'));
      expect(dealNumbers, contains('D-DSK-000002'));
      expect(
        dealNumbers,
        isNot(contains('D-DSK-000003')),
      ); // completed excluded
      expect(dealNumbers, isNot(contains('D-DSK-000004'))); // draft excluded
      expect(dealNumbers, isNot(contains('D-DSK-000005'))); // reversed excluded
    });

    test('Scopes strictly by purchase_date per DT-02 invariant', () async {
      final oct10Filter = PendingSaleReportFilter(
        fromDate: const BusinessDate(2026, 10, 10),
        toDate: const BusinessDate(2026, 10, 31),
      );
      final report = await service.getPendingSaleReport(oct10Filter);

      // Deal 1 was purchased on 2026-10-05, so only Deal 2 (purchased 2026-10-15) is returned
      expect(report.items.length, equals(1));
      expect(report.items.first.dealNumber, equals('D-DSK-000002'));
    });

    test(
      'Strictly NO customer, selling price, or profit numbers are invented',
      () async {
        final report = await service.getPendingSaleReport(
          const PendingSaleReportFilter(),
        );
        final item1 = report.items.firstWhere(
          (i) => i.dealNumber == 'D-DSK-000001',
        );
        final item2 = report.items.firstWhere(
          (i) => i.dealNumber == 'D-DSK-000002',
        );

        // Deal 1 valuation:
        expect(item1.purchaseCost.paisa, equals(100000000));
        expect(item1.directExpenses.paisa, equals(0));
        expect(item1.totalInventoryCostBasis.paisa, equals(100000000));

        // Deal 2 valuation (with capitalized direct freight):
        expect(item2.purchaseCost.paisa, equals(78000000));
        expect(item2.directExpenses.paisa, equals(12000000));
        expect(
          item2.totalInventoryCostBasis.paisa,
          equals(90000000),
        ); // PKR 900,000

        // Overall summary metrics:
        expect(report.summary.totalPendingDealsCount, equals(2));
        expect(report.summary.totalUnsoldWeight.inMt, equals(70.0));
        expect(report.summary.totalPurchaseCost.paisa, equals(178000000));
        expect(report.summary.totalDirectExpenses.paisa, equals(12000000));
        expect(report.summary.totalInventoryCostBasis.paisa, equals(190000000));
      },
    );

    test('Supplier settlement status is derived SOLELY from linked vouchers (CT-046 / FN-04)', () async {
      // Add an unreferenced payment voucher to Supplier 2 without deal reference:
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
              dealId: const Value(null), // Unreferenced!
              amountPaisa: 38000000,
              paymentDate: '2026-10-18',
              createdAt: DateTime(2026, 10, 18),
            ),
          );

      final report = await service.getPendingSaleReport(
        const PendingSaleReportFilter(),
      );
      final item1 = report.items.firstWhere(
        (i) => i.dealNumber == 'D-DSK-000001',
      );
      final item2 = report.items.firstWhere(
        (i) => i.dealNumber == 'D-DSK-000002',
      );

      // Deal 1 has linked payment of 1,000,000 PKR -> Paid
      expect(item1.supplierPaymentStatus, equals(DealPaymentStatus.paid));
      expect(item1.supplierPaidAmount.paisa, equals(100000000));
      expect(item1.supplierRemainingPayable.paisa, equals(0));

      // Deal 2 has linked payment of 400,000 PKR.
      // Unreferenced payment of 380,000 to Supplier 2 MUST NOT be credited to Deal 2!
      expect(item2.supplierPaymentStatus, equals(DealPaymentStatus.partial));
      expect(item2.supplierPaidAmount.paisa, equals(40000000));
      expect(
        item2.supplierRemainingPayable.paisa,
        equals(38000000),
      ); // 780,000 - 400,000 = 380,000
    });

    test(
      'Filters by supplier party, settlement status, and search query',
      () async {
        // Filter by supplier 1
        final supp1Report = await service.getPendingSaleReport(
          PendingSaleReportFilter(supplierPartyId: supplier1Id),
        );
        expect(supp1Report.items.length, equals(1));
        expect(supp1Report.items.first.dealNumber, equals('D-DSK-000001'));

        // Filter by settlement status Partial
        final partialReport = await service.getPendingSaleReport(
          const PendingSaleReportFilter(
            supplierPaymentStatus: DealPaymentStatus.partial,
          ),
        );
        expect(partialReport.items.length, equals(1));
        expect(partialReport.items.first.dealNumber, equals('D-DSK-000002'));

        // Search query
        final searchReport = await service.getPendingSaleReport(
          const PendingSaleReportFilter(searchQuery: 'Sor-Range'),
        );
        expect(searchReport.items.length, equals(1));
        expect(searchReport.items.first.dealNumber, equals('D-DSK-000002'));
      },
    );

    test(
      'Holding days is accurately calculated relative to reference date',
      () async {
        final report = await service.getPendingSaleReport(
          const PendingSaleReportFilter(),
          currentDate: DateTime(2026, 10, 20),
        );
        final item1 = report.items.firstWhere(
          (i) => i.dealNumber == 'D-DSK-000001',
        );
        final item2 = report.items.firstWhere(
          (i) => i.dealNumber == 'D-DSK-000002',
        );

        // Deal 1 purchased on 2026-10-05, current 2026-10-20 -> 15 days
        expect(item1.holdingDays, equals(15));
        // Deal 2 purchased on 2026-10-15, current 2026-10-20 -> 5 days
        expect(item2.holdingDays, equals(5));
      },
    );

    test(
      'Generates pure-read CSV export with all columns and totals line',
      () async {
        final report = await service.getPendingSaleReport(
          const PendingSaleReportFilter(),
        );
        final csv = service.generateCsvReport(
          items: report.items,
          summary: report.summary,
        );

        expect(
          csv,
          contains('Deal Number,Purchase Date,Holding Days,Supplier Party'),
        );
        expect(csv, contains('D-DSK-000001'));
        expect(csv, contains('D-DSK-000002'));
        expect(csv, contains('Balochistan Mines Supplier'));
        expect(csv, contains('Khyber Coal Corporation'));
        expect(
          csv,
          contains('TOTALS (2 Pending Sales / Virtual Inventory loads)'),
        );
      },
    );

    test('Generates high-fidelity PDF report bytes without error', () async {
      final report = await service.getPendingSaleReport(
        const PendingSaleReportFilter(),
      );
      final profile = DealerProfile(
        id: 'dp-1',
        businessName: 'Afridi Coal Traders',
        contactPhone: '+92 300 1234567',
        address: 'Quetta, Balochistan',
        createdAt: DateTime(2026, 1, 1),
        updatedAt: DateTime(2026, 1, 1),
      );

      final pdfBytes = await service.generatePdfReport(
        items: report.items,
        summary: report.summary,
        profile: profile,
      );

      expect(pdfBytes, isNotEmpty);
      expect(pdfBytes.length, greaterThan(1000));
    });
  });
}
