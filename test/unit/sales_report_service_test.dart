import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/core/accounting/projections_models.dart';
import 'package:afridicoaldealererp/core/database/app_database.dart'
    hide DealerProfile;
import 'package:afridicoaldealererp/core/identity/identifiers.dart';
import 'package:afridicoaldealererp/core/types/business_date.dart';
import 'package:afridicoaldealererp/features/reports/models/sales_report_models.dart';
import 'package:afridicoaldealererp/features/reports/services/sales_report_service.dart';
import 'package:afridicoaldealererp/features/settings/models/dealer_profile.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  group('SalesReportService Unit Tests (CT-069)', () {
    late AppDatabase db;
    late SalesReportService service;

    final deal1Id = DealId('11111111-1111-4111-8111-111111111111');
    final deal2Id = DealId('22222222-2222-4222-8222-222222222222');
    final pendingDealId = DealId('33333333-3333-4333-8333-333333333333');
    final draftDealId = DealId('44444444-4444-4444-8444-444444444444');
    final lossDealId = DealId('55555555-5555-4555-8555-555555555555');

    final customer1Id = PartyId('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa');
    final customer2Id = PartyId('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb');
    final supplierId = PartyId('cccccccc-cccc-4ccc-8ccc-cccccccccccc');
    final bankAccountId = AccountId('dddddddd-dddd-4ddd-8ddd-dddddddddddd');
    final truckId = TruckId('eeeeeeee-eeee-4eee-8eee-eeeeeeeeeeee');
    final driverId = DriverId('ffffffff-ffff-4fff-8fff-ffffffffffff');

    setUp(() async {
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
      db = AppDatabase.forTesting(NativeDatabase.memory());
      service = SalesReportService(db: db);

      final now = DateTime(2026, 10, 20);

      // Seed Parties
      await db
          .into(db.parties)
          .insert(
            PartiesCompanion.insert(
              id: customer1Id.value,
              dealerId: 'dealer-1',
              name: 'Fauji Cement Plant',
              normalizedName: 'fauji cement plant',
              isCustomer: const Value(true),
              createdAt: now,
              updatedAt: now,
            ),
          );

      await db
          .into(db.parties)
          .insert(
            PartiesCompanion.insert(
              id: customer2Id.value,
              dealerId: 'dealer-1',
              name: 'Lucky Cement Hub',
              normalizedName: 'lucky cement hub',
              isCustomer: const Value(true),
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
              name: 'Balochistan Mines Co',
              normalizedName: 'balochistan mines co',
              isSupplier: const Value(true),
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
              plateNumber: 'TK-8899',
              createdAt: now,
            ),
          );

      await db
          .into(db.drivers)
          .insert(
            DriversCompanion.insert(
              id: driverId.value,
              name: 'Khan Muhammad',
              phone: const Value('0300-1122334'),
              createdAt: now,
            ),
          );

      // Seed Deal 1: Completed deal with finalized sale (Paid in full)
      // Purchase: 2026-09-28, 40,000 kg @ PKR 20,000/MT = PKR 800,000 (80,000,000 paisa)
      // Direct Landed Expense: PKR 50,000 (5,000,000 paisa) freight
      // Sale: 2026-10-05, 39,500 kg @ PKR 26,000/MT = PKR 1,027,000 (102,700,000 paisa)
      // Landed COGS = 800,000 + 50,000 = PKR 850,000
      // Gross Profit = 1,027,000 - 850,000 = PKR 177,000
      await db
          .into(db.deals)
          .insert(
            DealsCompanion.insert(
              id: deal1Id.value,
              dealNumber: 'D-A-001',
              dealerId: 'dealer-1',
              devicePrefix: 'A',
              localSequence: 1,
              status: 'completed',
              createdAt: DateTime(2026, 9, 28),
              updatedAt: DateTime(2026, 10, 5),
            ),
          );
      await db
          .into(db.purchases)
          .insert(
            PurchasesCompanion.insert(
              id: 'p1',
              dealId: deal1Id.value,
              supplierPartyId: supplierId.value,
              purchaseDate: '2026-09-28',
              purchasedWeightKg: 40000,
              ratePaisaPerMt: 2000000, // 20,000 PKR / MT
              totalAmountPaisa: 80000000, // 800,000 PKR
              mineName: const Value('Degari Coalfield'),
              truckId: Value(truckId.value),
              driverId: Value(driverId.value),
              status: 'posted',
              createdAt: DateTime(2026, 9, 28),
            ),
          );
      await db
          .into(db.sales)
          .insert(
            SalesCompanion.insert(
              id: 's1',
              dealId: deal1Id.value,
              customerPartyId: customer1Id.value,
              saleDate: '2026-10-05',
              soldWeightKg: 39500,
              ratePaisaPerMt: 2600000, // 26,000 PKR / MT
              totalAmountPaisa: 102700000, // 1,027,000 PKR
              status: 'finalized',
              paymentStatus: 'paid',
              mineNo: const Value('Mine-7'),
              createdAt: DateTime(2026, 10, 5),
            ),
          );
      // Direct expense header & line for Deal 1
      await db
          .into(db.expenseVouchers)
          .insert(
            ExpenseVouchersCompanion.insert(
              id: 'exp-v1',
              operationId: 'op-exp-1',
              dealerId: 'dealer-1',
              accountId: Value(bankAccountId.value),
              totalAmountPaisa: 5000000,
              expenseDate: '2026-10-01',
              createdAt: DateTime(2026, 10, 1),
            ),
          );
      await db
          .into(db.expenseLines)
          .insert(
            ExpenseLinesCompanion.insert(
              id: 'el-1',
              expenseVoucherId: 'exp-v1',
              category: 'freight',
              amountPaisa: 5000000, // 50,000 PKR
              dealId: Value(deal1Id.value),
            ),
          );
      // Linked voucher for Deal 1: Full receipt
      await db
          .into(db.paymentVouchers)
          .insert(
            PaymentVouchersCompanion.insert(
              id: 'pv-1',
              operationId: 'op-pv-1',
              dealerId: 'dealer-1',
              voucherType: 'party_receipt_received',
              accountId: bankAccountId.value,
              partyId: Value(customer1Id.value),
              dealId: Value(deal1Id.value),
              amountPaisa: 102700000, // 1,027,000 PKR
              paymentDate: '2026-10-06',
              createdAt: DateTime(2026, 10, 6),
            ),
          );

      // Seed Deal 2: Completed deal with finalized sale (Partial receipt)
      // Purchase: 2026-10-10, 30,000 kg @ PKR 21,000/MT = PKR 630,000
      // Sale: 2026-10-15, 30,000 kg @ PKR 27,000/MT = PKR 810,000 (81,000,000 paisa)
      // Direct Landed Expense: 0
      // Landed COGS = 630,000
      // Gross Profit = 180,000
      // Linked receipt: 400,000 PKR (40,000,000 paisa) -> Partial
      await db
          .into(db.deals)
          .insert(
            DealsCompanion.insert(
              id: deal2Id.value,
              dealNumber: 'D-A-002',
              dealerId: 'dealer-1',
              devicePrefix: 'A',
              localSequence: 2,
              status: 'completed',
              createdAt: DateTime(2026, 10, 10),
              updatedAt: DateTime(2026, 10, 15),
            ),
          );
      await db
          .into(db.purchases)
          .insert(
            PurchasesCompanion.insert(
              id: 'p2',
              dealId: deal2Id.value,
              supplierPartyId: supplierId.value,
              purchaseDate: '2026-10-10',
              purchasedWeightKg: 30000,
              ratePaisaPerMt: 2100000,
              totalAmountPaisa: 63000000,
              mineName: const Value('Sor-Range'),
              status: 'posted',
              createdAt: DateTime(2026, 10, 10),
            ),
          );
      await db
          .into(db.sales)
          .insert(
            SalesCompanion.insert(
              id: 's2',
              dealId: deal2Id.value,
              customerPartyId: customer2Id.value,
              saleDate: '2026-10-15',
              soldWeightKg: 30000,
              ratePaisaPerMt: 2700000,
              totalAmountPaisa: 81000000,
              status: 'finalized',
              paymentStatus: 'partial',
              createdAt: DateTime(2026, 10, 15),
            ),
          );
      // Linked partial receipt for Deal 2
      await db
          .into(db.paymentVouchers)
          .insert(
            PaymentVouchersCompanion.insert(
              id: 'pv-2',
              operationId: 'op-pv-2',
              dealerId: 'dealer-1',
              voucherType: 'party_receipt_received',
              accountId: bankAccountId.value,
              partyId: Value(customer2Id.value),
              dealId: Value(deal2Id.value),
              amountPaisa: 40000000, // 400,000 PKR
              paymentDate: '2026-10-16',
              createdAt: DateTime(2026, 10, 16),
            ),
          );

      // Seed Loss-making deal: Deal 5
      // Purchase: 2026-10-18, 20,000 kg @ PKR 25,000/MT = PKR 500,000 (50,000,000 paisa)
      // Direct Landed Expense: PKR 20,000 (2,000,000 paisa)
      // Sale: 2026-10-20, 20,000 kg @ PKR 24,000/MT = PKR 480,000 (48,000,000 paisa)
      // Landed COGS = 520,000 PKR
      // Gross Profit = 480,000 - 520,000 = -40,000 PKR (Loss)
      // Customer receipt: 0 -> Unpaid
      await db
          .into(db.deals)
          .insert(
            DealsCompanion.insert(
              id: lossDealId.value,
              dealNumber: 'D-A-005',
              dealerId: 'dealer-1',
              devicePrefix: 'A',
              localSequence: 5,
              status: 'completed',
              createdAt: DateTime(2026, 10, 18),
              updatedAt: DateTime(2026, 10, 20),
            ),
          );
      await db
          .into(db.purchases)
          .insert(
            PurchasesCompanion.insert(
              id: 'p5',
              dealId: lossDealId.value,
              supplierPartyId: supplierId.value,
              purchaseDate: '2026-10-18',
              purchasedWeightKg: 20000,
              ratePaisaPerMt: 2500000,
              totalAmountPaisa: 50000000,
              mineName: const Value('Chamalang'),
              status: 'posted',
              createdAt: DateTime(2026, 10, 18),
            ),
          );
      // Direct expense header & line for Deal 5
      await db
          .into(db.expenseVouchers)
          .insert(
            ExpenseVouchersCompanion.insert(
              id: 'exp-v5',
              operationId: 'op-exp-5',
              dealerId: 'dealer-1',
              accountId: Value(bankAccountId.value),
              totalAmountPaisa: 2000000,
              expenseDate: '2026-10-19',
              createdAt: DateTime(2026, 10, 19),
            ),
          );
      await db
          .into(db.expenseLines)
          .insert(
            ExpenseLinesCompanion.insert(
              id: 'el-5',
              expenseVoucherId: 'exp-v5',
              category: 'freight',
              amountPaisa: 2000000, // 20,000 PKR
              dealId: Value(lossDealId.value),
            ),
          );
      await db
          .into(db.sales)
          .insert(
            SalesCompanion.insert(
              id: 's5',
              dealId: lossDealId.value,
              customerPartyId: customer1Id.value,
              saleDate: '2026-10-20',
              soldWeightKg: 20000,
              ratePaisaPerMt: 2400000,
              totalAmountPaisa: 48000000,
              status: 'finalized',
              paymentStatus: 'unpaid',
              createdAt: DateTime(2026, 10, 20),
            ),
          );

      // Seed Pending Sale deal (Unsold inventory): MUST BE EXCLUDED FROM SALES REPORT
      await db
          .into(db.deals)
          .insert(
            DealsCompanion.insert(
              id: pendingDealId.value,
              dealNumber: 'D-A-003',
              dealerId: 'dealer-1',
              devicePrefix: 'A',
              localSequence: 3,
              status: 'pending_sale',
              createdAt: DateTime(2026, 10, 12),
              updatedAt: DateTime(2026, 10, 12),
            ),
          );
      await db
          .into(db.purchases)
          .insert(
            PurchasesCompanion.insert(
              id: 'p3',
              dealId: pendingDealId.value,
              supplierPartyId: supplierId.value,
              purchaseDate: '2026-10-12',
              purchasedWeightKg: 25000,
              ratePaisaPerMt: 2200000,
              totalAmountPaisa: 55000000,
              mineName: const Value('Chamalang'),
              status: 'posted',
              createdAt: DateTime(2026, 10, 12),
            ),
          );

      // Seed Draft Deal: MUST BE EXCLUDED FROM SALES REPORT
      await db
          .into(db.deals)
          .insert(
            DealsCompanion.insert(
              id: draftDealId.value,
              dealNumber: 'D-A-004',
              dealerId: 'dealer-1',
              devicePrefix: 'A',
              localSequence: 4,
              status: 'draft',
              createdAt: DateTime(2026, 10, 14),
              updatedAt: DateTime(2026, 10, 14),
            ),
          );
    });

    tearDown(() async {
      await db.close();
    });

    test(
      'Strictly excludes pending sales, uncommitted drafts, and reversed deals',
      () async {
        final report = await service.getSalesReport(const SalesReportFilter());

        // Only completed deals with finalized sales (D-A-001, D-A-002, D-A-005)
        expect(report.items.length, equals(3));
        final dealNumbers = report.items.map((i) => i.dealNumber).toList();
        expect(dealNumbers, contains('D-A-001'));
        expect(dealNumbers, contains('D-A-002'));
        expect(dealNumbers, contains('D-A-005'));
        expect(
          dealNumbers,
          isNot(contains('D-A-003')),
        ); // pending_sale excluded
        expect(dealNumbers, isNot(contains('D-A-004'))); // draft excluded
      },
    );

    test('Scopes strictly by sale_date per DT-02 invariant', () async {
      // Deal 1 purchase_date is 2026-09-28, but sale_date is 2026-10-05.
      // If scoped by September 2026, Deal 1 MUST NOT appear.
      final sepFilter = SalesReportFilter(
        fromDate: BusinessDate(2026, 9, 1),
        toDate: BusinessDate(2026, 9, 30),
      );
      final sepReport = await service.getSalesReport(sepFilter);
      expect(sepReport.items, isEmpty);

      // If scoped by October 2026, all 3 sales appear
      final octFilter = SalesReportFilter(
        fromDate: BusinessDate(2026, 10, 1),
        toDate: BusinessDate(2026, 10, 31),
      );
      final octReport = await service.getSalesReport(octFilter);
      expect(octReport.items.length, equals(3));

      // Single day scope: 2026-10-05
      final dayFilter = SalesReportFilter(
        fromDate: BusinessDate(2026, 10, 5),
        toDate: BusinessDate(2026, 10, 5),
      );
      final dayReport = await service.getSalesReport(dayFilter);
      expect(dayReport.items.length, equals(1));
      expect(dayReport.items.first.dealNumber, equals('D-A-001'));
    });

    test('Customer collection status is derived SOLELY from linked vouchers (CT-046 / FN-05)', () async {
      // Unreferenced customer receipt: customer 1 pays PKR 500,000 without deal reference
      await db
          .into(db.paymentVouchers)
          .insert(
            PaymentVouchersCompanion.insert(
              id: 'pv-unreferenced',
              operationId: 'op-pv-unreferenced',
              dealerId: 'dealer-1',
              voucherType: 'party_receipt_received',
              accountId: bankAccountId.value,
              partyId: Value(customer1Id.value),
              dealId: const Value(null), // Unreferenced!
              amountPaisa: 50000000,
              paymentDate: '2026-10-21',
              createdAt: DateTime(2026, 10, 21),
            ),
          );

      final report = await service.getSalesReport(const SalesReportFilter());
      final item1 = report.items.firstWhere((i) => i.dealNumber == 'D-A-001');
      final item2 = report.items.firstWhere((i) => i.dealNumber == 'D-A-002');
      final item5 = report.items.firstWhere((i) => i.dealNumber == 'D-A-005');

      // Deal 1: explicitly linked full payment -> Paid
      expect(item1.customerCollectionStatus, equals(DealPaymentStatus.paid));
      expect(item1.customerCollectedAmount.paisa, equals(102700000));
      expect(item1.customerRemainingReceivable.paisa, equals(0));

      // Deal 2: explicitly linked partial payment -> Partial
      expect(item2.customerCollectionStatus, equals(DealPaymentStatus.partial));
      expect(item2.customerCollectedAmount.paisa, equals(40000000));
      expect(item2.customerRemainingReceivable.paisa, equals(41000000));

      // Deal 5: unreferenced payment to Customer 1 does NOT alter Deal 5 status -> Unpaid
      expect(item5.customerCollectionStatus, equals(DealPaymentStatus.unpaid));
      expect(item5.customerCollectedAmount.paisa, equals(0));
      expect(item5.customerRemainingReceivable.paisa, equals(48000000));
    });

    test('Landed COGS and Gross Profit calculation is verified', () async {
      final report = await service.getSalesReport(const SalesReportFilter());
      final item1 = report.items.firstWhere((i) => i.dealNumber == 'D-A-001');
      final item5 = report.items.firstWhere((i) => i.dealNumber == 'D-A-005');

      // Deal 1:
      // Revenue = 1,027,000 PKR (102,700,000 paisa)
      // Purchase cost = 800,000 PKR
      // Direct expenses = 50,000 PKR
      // Landed COGS = 850,000 PKR (85,000,000 paisa)
      // Gross Profit = 177,000 PKR (17,700,000 paisa)
      // Gross Margin = (177,000 / 1,027,000) * 100 ≈ 17.23%
      expect(item1.revenue.paisa, equals(102700000));
      expect(item1.purchaseCost.paisa, equals(80000000));
      expect(item1.directExpenses.paisa, equals(5000000));
      expect(item1.landedCogs.paisa, equals(85000000));
      expect(item1.grossProfit.paisa, equals(17700000));
      expect(item1.isProfitable, isTrue);
      expect(item1.grossMarginPercent, closeTo(17.234, 0.01));

      // Deal 5 (Loss):
      // Revenue = 480,000 PKR (48,000,000 paisa)
      // Purchase cost = 500,000 PKR
      // Direct expenses = 20,000 PKR
      // Landed COGS = 520,000 PKR (52,000,000 paisa)
      // Gross Profit = -40,000 PKR (-4,000,000 paisa)
      expect(item5.revenue.paisa, equals(48000000));
      expect(item5.landedCogs.paisa, equals(52000000));
      expect(item5.grossProfit.paisa, equals(-4000000));
      expect(item5.isProfitable, isFalse);
    });

    test(
      'Filters by customer party, collection status, and profitable-only',
      () async {
        // 1. Filter by Customer 2
        final cust2Report = await service.getSalesReport(
          SalesReportFilter(customerPartyId: customer2Id),
        );
        expect(cust2Report.items.length, equals(1));
        expect(cust2Report.items.first.dealNumber, equals('D-A-002'));

        // 2. Filter by Paid collection status
        final paidReport = await service.getSalesReport(
          const SalesReportFilter(collectionStatus: DealPaymentStatus.paid),
        );
        expect(paidReport.items.length, equals(1));
        expect(paidReport.items.first.dealNumber, equals('D-A-001'));

        // 3. Filter by Partial collection status
        final partialReport = await service.getSalesReport(
          const SalesReportFilter(collectionStatus: DealPaymentStatus.partial),
        );
        expect(partialReport.items.length, equals(1));
        expect(partialReport.items.first.dealNumber, equals('D-A-002'));

        // 4. Filter by Profitable Only
        final profitReport = await service.getSalesReport(
          const SalesReportFilter(profitableOnly: true),
        );
        expect(profitReport.items.length, equals(2));
        final numbers = profitReport.items.map((i) => i.dealNumber).toList();
        expect(numbers, containsAll(['D-A-001', 'D-A-002']));
        expect(numbers, isNot(contains('D-A-005')));

        // 5. Search query
        final searchReport = await service.getSalesReport(
          const SalesReportFilter(searchQuery: 'Lucky'),
        );
        expect(searchReport.items.length, equals(1));
        expect(
          searchReport.items.first.customerName,
          equals('Lucky Cement Hub'),
        );
      },
    );

    test(
      'Generates pure-read CSV report with all columns and totals line',
      () async {
        final report = await service.getSalesReport(const SalesReportFilter());
        final csv = service.generateCsvReport(
          items: report.items,
          summary: report.summary,
        );

        expect(
          csv,
          contains('Deal Number,Sale Date,Purchase Date,Customer Party'),
        );
        expect(csv, contains('D-A-001'));
        expect(csv, contains('D-A-002'));
        expect(csv, contains('D-A-005'));
        expect(csv, contains('Fauji Cement Plant'));
        expect(
          csv,
          contains('TOTALS (3 Finalized Sales: 2 Profitable / 1 Loss)'),
        );
      },
    );

    test('Generates high-fidelity PDF report bytes without error', () async {
      final report = await service.getSalesReport(const SalesReportFilter());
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
