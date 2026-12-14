import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/core/accounting/projections_providers.dart';
import 'package:afridicoaldealererp/core/database/app_database.dart'
    hide DealerProfile;
import 'package:afridicoaldealererp/core/identity/identifiers.dart';
import 'package:afridicoaldealererp/core/types/business_date.dart';
import 'package:afridicoaldealererp/features/reports/services/profitability_report_service.dart';
import 'package:afridicoaldealererp/features/settings/models/dealer_profile.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  group('ProfitabilityReportService Unit Tests (CT-071)', () {
    late AppDatabase db;
    late ProfitabilityReportService service;

    final deal1Id = DealId('11111111-1111-4111-8111-111111111111');
    final deal2Id = DealId('22222222-2222-4222-8222-222222222222');

    final supplierId = PartyId('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa');
    final customerId = PartyId('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb');
    final bankAccountId = AccountId('cccccccc-cccc-4ccc-8ccc-cccccccccccc');

    setUp(() async {
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
      db = AppDatabase.forTesting(NativeDatabase.memory());
      service = ProfitabilityReportService(db: db);

      final now = DateTime(2026, 10, 20);

      // Seed Parties
      await db
          .into(db.parties)
          .insert(
            PartiesCompanion.insert(
              id: supplierId.value,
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
              id: customerId.value,
              dealerId: 'dealer-1',
              name: 'Lucky Cement Hub',
              normalizedName: 'lucky cement hub',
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

      // Deal 1: Prior Month Purchase (2026-09-15), Sold in Later Month (2026-10-10)
      // Purchase: 40 MT @ PKR 20,000 = PKR 800,000 (80,000,000 paisa)
      // Direct Landed Freight: PKR 50,000 (5,000,000 paisa)
      // Landed COGS = PKR 850,000
      // Sale: 2026-10-10, 40 MT @ PKR 27,500 = PKR 1,100,000 (110,000,000 paisa)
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
              createdAt: DateTime(2026, 9, 15),
              updatedAt: DateTime(2026, 10, 10),
            ),
          );
      await db
          .into(db.purchases)
          .insert(
            PurchasesCompanion.insert(
              id: 'p-1',
              dealId: deal1Id.value,
              supplierPartyId: supplierId.value,
              purchaseDate: '2026-09-15',
              purchasedWeightKg: 40000,
              ratePaisaPerMt: 2000000,
              totalAmountPaisa: 80000000,
              status: 'posted',
              createdAt: DateTime(2026, 9, 15),
            ),
          );
      await db
          .into(db.expenseVouchers)
          .insert(
            ExpenseVouchersCompanion.insert(
              id: 'ev-1',
              operationId: 'op-fr-1',
              dealerId: 'dealer-1',
              accountId: Value(bankAccountId.value),
              totalAmountPaisa: 5000000,
              expenseDate: '2026-09-16',
              createdAt: DateTime(2026, 9, 16),
            ),
          );
      await db
          .into(db.expenseLines)
          .insert(
            ExpenseLinesCompanion.insert(
              id: 'el-1',
              expenseVoucherId: 'ev-1',
              category: 'freight',
              dealId: Value(deal1Id.value),
              amountPaisa: 5000000,
            ),
          );
      await db
          .into(db.sales)
          .insert(
            SalesCompanion.insert(
              id: 's-1',
              dealId: deal1Id.value,
              customerPartyId: customerId.value,
              saleDate: '2026-10-10',
              soldWeightKg: 40000,
              ratePaisaPerMt: 2750000,
              totalAmountPaisa: 110000000,
              status: 'finalized',
              paymentStatus: 'paid',
              createdAt: DateTime(2026, 10, 10),
            ),
          );

      // Deal 2: Pending Sale Deal in October 2026 (Unsold virtual inventory)
      // Purchase: 30 MT @ PKR 22,000 = PKR 660,000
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
              createdAt: DateTime(2026, 10, 12),
              updatedAt: DateTime(2026, 10, 12),
            ),
          );
      await db
          .into(db.purchases)
          .insert(
            PurchasesCompanion.insert(
              id: 'p-2',
              dealId: deal2Id.value,
              supplierPartyId: supplierId.value,
              purchaseDate: '2026-10-12',
              purchasedWeightKg: 30000,
              ratePaisaPerMt: 2200000,
              totalAmountPaisa: 66000000,
              status: 'posted',
              createdAt: DateTime(2026, 10, 12),
            ),
          );
      await db
          .into(db.virtualInventoryLots)
          .insert(
            VirtualInventoryLotsCompanion.insert(
              id: 'lot-2',
              dealId: deal2Id.value,
              weightKg: 30000,
              costBasisPaisa: 66000000,
              createdAt: DateTime(2026, 10, 12),
            ),
          );

      // General Operating Expense in October 2026: Office Rent PKR 30,000 (3,000,000 paisa)
      await db
          .into(db.expenseVouchers)
          .insert(
            ExpenseVouchersCompanion.insert(
              id: 'ev-gen-1',
              operationId: 'op-rent-1',
              dealerId: 'dealer-1',
              accountId: Value(bankAccountId.value),
              totalAmountPaisa: 3000000,
              expenseDate: '2026-10-01',
              createdAt: DateTime(2026, 10, 1),
            ),
          );
      await db
          .into(db.expenseLines)
          .insert(
            ExpenseLinesCompanion.insert(
              id: 'el-gen-1',
              expenseVoucherId: 'ev-gen-1',
              category: 'general',
              dealId: const Value(null), // General overhead
              amountPaisa: 3000000,
            ),
          );

      // Owner Drawing in October 2026: PKR 100,000 (10,000,000 paisa)
      // STRICT INVARIANT: Equity reduction, must NEVER be deducted from operating profit!
      await db
          .into(db.paymentVouchers)
          .insert(
            PaymentVouchersCompanion.insert(
              id: 'pv-draw-1',
              operationId: 'op-draw-1',
              dealerId: 'dealer-1',
              voucherType: 'owner_drawing',
              accountId: bankAccountId.value,
              partyId: const Value(null),
              dealId: const Value(null),
              amountPaisa: 10000000,
              paymentDate: '2026-10-15',
              createdAt: DateTime(2026, 10, 15),
            ),
          );
    });

    tearDown(() async {
      await db.close();
    });

    test('Purchase in prior month recognized in COGS only with later sale (DL-06 / CT-071 Acceptance)', () async {
      // 1. September 2026 Period (Purchase made, no sale finalized yet)
      final sepFilter = PeriodDateFilter(
        fromDate: const BusinessDate(2026, 9, 1),
        toDate: const BusinessDate(2026, 9, 30),
      );
      final sepReport = await service.getProfitabilityReport(sepFilter);

      // In September: Zero revenue and Zero COGS recognized
      expect(sepReport.pnl.totalRevenue.paisa, equals(0));
      expect(sepReport.pnl.totalCogs.paisa, equals(0));
      expect(sepReport.pnl.grossProfit.paisa, equals(0));
      expect(sepReport.pnl.finalizedDealsCount, equals(0));

      // 2. October 2026 Period (Sale finalized on 2026-10-10)
      final octFilter = PeriodDateFilter(
        fromDate: const BusinessDate(2026, 10, 1),
        toDate: const BusinessDate(2026, 10, 31),
      );
      final octReport = await service.getProfitabilityReport(octFilter);

      // In October: September purchase cost (800,000) + freight (50,000) is recognized in COGS
      expect(octReport.pnl.finalizedDealsCount, equals(1));
      expect(
        octReport.pnl.totalRevenue.paisa,
        equals(110000000),
      ); // PKR 1,100,000
      expect(
        octReport.pnl.coalPurchaseCogs.paisa,
        equals(80000000),
      ); // PKR 800,000
      expect(
        octReport.pnl.directExpensesCogs.paisa,
        equals(5000000),
      ); // PKR 50,000
      expect(octReport.pnl.totalCogs.paisa, equals(85000000)); // PKR 850,000
      expect(octReport.pnl.grossProfit.paisa, equals(25000000)); // PKR 250,000
      expect(octReport.pnl.grossMarginPercent, closeTo(22.727, 0.01));
    });

    test('Owner drawings are strictly excluded from operating expenses and net profit (CT-071 Acceptance)', () async {
      final octFilter = PeriodDateFilter(
        fromDate: const BusinessDate(2026, 10, 1),
        toDate: const BusinessDate(2026, 10, 31),
      );
      final report = await service.getProfitabilityReport(octFilter);

      // Gross profit = 250,000 PKR
      // General operating overhead = 30,000 PKR (office rent)
      // Net operating profit = 250,000 - 30,000 = 220,000 PKR
      expect(report.pnl.grossProfit.paisa, equals(25000000));
      expect(report.pnl.generalOperatingExpenses.paisa, equals(3000000));
      expect(
        report.pnl.netOperatingProfit.paisa,
        equals(22000000),
      ); // PKR 220,000

      // Owner drawings of 100,000 PKR must NOT reduce net operating profit!
      expect(report.pnl.ownerDrawings.paisa, equals(10000000)); // PKR 100,000
      expect(
        report.pnl.netOperatingProfit.paisa,
        isNot(equals(12000000)),
      ); // NOT 220k - 100k
    });

    test('Pending sales remain virtual inventory and are excluded from revenue and net profit', () async {
      final octFilter = PeriodDateFilter(
        fromDate: const BusinessDate(2026, 10, 1),
        toDate: const BusinessDate(2026, 10, 31),
      );
      final report = await service.getProfitabilityReport(octFilter);

      // Deal 2 is pending sale: 1 pending deal, cost basis = 660,000 PKR
      expect(report.pnl.pendingDealsCount, equals(1));
      expect(report.pnl.unsoldInventoryCostBasis.paisa, equals(66000000));

      // Revenue and COGS only count the 1 finalized sale (Deal 1)
      expect(report.pnl.finalizedDealsCount, equals(1));
    });

    test(
      'Generates pure-read CSV export with Income Statement and Deal Ledger',
      () async {
        final report = await service.getProfitabilityReport(
          const PeriodDateFilter(),
        );
        final csv = service.generateCsvReport(
          pnl: report.pnl,
          deals: report.deals,
        );

        expect(csv, contains('PERIOD INCOME STATEMENT'));
        expect(csv, contains('Operating Sales Revenue'));
        expect(csv, contains('Coal Purchase Cost Basis'));
        expect(csv, contains('Direct Landed Expenses'));
        expect(csv, contains('Total Cost of Goods Sold'));
        expect(csv, contains('Realized Gross Profit (Accounting)'));
        expect(csv, contains('Trading Profit'));
        expect(csv, contains('Other Loss Adjustment'));
        expect(csv, contains('Shortage COGS Adjustment'));
        expect(csv, contains('General Operating Expenses'));
        expect(csv, contains('Net Operating Profit'));
        expect(csv, contains('Owner Drawings (Equity Distribution)'));
        expect(csv, contains('Unsold Virtual Inventory Cost Basis'));
        expect(csv, contains('ITEMIZED DEAL PROFITABILITY LEDGER'));
        expect(csv, contains('D-DSK-000001'));
        expect(csv, contains('D-DSK-000002'));
      },
    );

    test('Generates high-fidelity PDF report bytes without error', () async {
      final report = await service.getProfitabilityReport(
        const PeriodDateFilter(),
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
        pnl: report.pnl,
        deals: report.deals,
        profile: profile,
      );

      expect(pdfBytes, isNotEmpty);
      expect(pdfBytes.length, greaterThan(1000));
    });
  });
}
