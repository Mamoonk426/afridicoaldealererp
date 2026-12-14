import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/core/database/app_database.dart'
    hide DealerProfile;
import 'package:afridicoaldealererp/core/identity/identifiers.dart';
import 'package:afridicoaldealererp/core/types/business_date.dart';
import 'package:afridicoaldealererp/features/reports/models/expense_report_models.dart';
import 'package:afridicoaldealererp/features/reports/services/expense_report_service.dart';
import 'package:afridicoaldealererp/features/settings/models/dealer_profile.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  group('ExpenseReportService Unit Tests (CT-074)', () {
    late AppDatabase db;
    late ExpenseReportService service;

    final bankAccountId = AccountId('11111111-1111-4111-8111-111111111111');
    final completedDealId = DealId('22222222-2222-4222-8222-222222222222');
    final pendingDealId = DealId('33333333-3333-4333-8333-333333333333');

    setUp(() async {
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
      db = AppDatabase.forTesting(NativeDatabase.memory());
      service = ExpenseReportService(db: db);

      final now = DateTime(2026, 10, 20);

      // Seed Bank Account
      await db
          .into(db.bankAccounts)
          .insert(
            BankAccountsCompanion.insert(
              id: bankAccountId.value,
              dealerId: 'dealer-1',
              accountType: 'BANK',
              accountLabel: 'Meezan Current',
              bankName: const Value('Meezan Bank Ltd'),
              accountNumber: const Value('0102030405'),
              createdAt: now,
            ),
          );

      // Seed Deals: Deal 1 completed, Deal 2 pending_sale
      await db
          .into(db.deals)
          .insert(
            DealsCompanion.insert(
              id: completedDealId.value,
              dealerId: 'dealer-1',
              dealNumber: 'D-001',
              devicePrefix: 'DSK',
              localSequence: 1,
              status: 'completed',
              createdAt: now,
              updatedAt: now,
            ),
          );

      await db
          .into(db.deals)
          .insert(
            DealsCompanion.insert(
              id: pendingDealId.value,
              dealerId: 'dealer-1',
              dealNumber: 'D-002',
              devicePrefix: 'DSK',
              localSequence: 2,
              status: 'pending_sale',
              createdAt: now,
              updatedAt: now,
            ),
          );

      // --- EXPENSE VOUCHER 1: Direct Landed Cost on Completed Deal 1 ---
      // Date: 2026-10-05, Total: 40,000 PKR Freight
      await db
          .into(db.expenseVouchers)
          .insert(
            ExpenseVouchersCompanion.insert(
              id: 'ev-1',
              operationId: 'op-exp-1',
              dealerId: 'dealer-1',
              accountId: Value(bankAccountId.value),
              totalAmountPaisa: 4000000, // 40,000 PKR
              expenseDate: '2026-10-05',
              description: const Value('Coal Freight D-001'),
              createdAt: DateTime(2026, 10, 5),
            ),
          );
      await db
          .into(db.expenseLines)
          .insert(
            ExpenseLinesCompanion.insert(
              id: 'el-1',
              expenseVoucherId: 'ev-1',
              category: 'freight',
              dealId: Value(completedDealId.value),
              amountPaisa: 4000000,
              notes: const Value('Freight from Degari mine to yard'),
            ),
          );

      // --- EXPENSE VOUCHER 2: Direct Landed Cost on Unsold Deal 2 ---
      // Date: 2026-10-10, Total: 30,000 PKR (25,000 Freight + 5,000 Loading)
      await db
          .into(db.expenseVouchers)
          .insert(
            ExpenseVouchersCompanion.insert(
              id: 'ev-2',
              operationId: 'op-exp-2',
              dealerId: 'dealer-1',
              accountId: Value(bankAccountId.value),
              totalAmountPaisa: 3000000, // 30,000 PKR
              expenseDate: '2026-10-10',
              description: const Value('Landed Costs D-002'),
              createdAt: DateTime(2026, 10, 10),
            ),
          );
      await db
          .into(db.expenseLines)
          .insert(
            ExpenseLinesCompanion.insert(
              id: 'el-2',
              expenseVoucherId: 'ev-2',
              category: 'freight',
              dealId: Value(pendingDealId.value),
              amountPaisa: 2500000, // 25,000 PKR
              notes: const Value('Quetta to Rawalpindi transport'),
            ),
          );
      await db
          .into(db.expenseLines)
          .insert(
            ExpenseLinesCompanion.insert(
              id: 'el-3',
              expenseVoucherId: 'ev-2',
              category: 'loading',
              dealId: Value(pendingDealId.value),
              amountPaisa: 500000, // 5,000 PKR
              notes: const Value('Labour loading charges at pithead'),
            ),
          );

      // --- EXPENSE VOUCHER 3: General Operating Overhead (No Deal Attribution) ---
      // Date: 2026-10-12, Total: 65,000 PKR (50,000 Rent + 10,000 Utilities + 5,000 Tea)
      await db
          .into(db.expenseVouchers)
          .insert(
            ExpenseVouchersCompanion.insert(
              id: 'ev-3',
              operationId: 'op-exp-3',
              dealerId: 'dealer-1',
              accountId: Value(bankAccountId.value),
              totalAmountPaisa: 6500000, // 65,000 PKR
              expenseDate: '2026-10-12',
              description: const Value('October Yard & Office Overhead'),
              createdAt: DateTime(2026, 10, 12),
            ),
          );
      await db
          .into(db.expenseLines)
          .insert(
            ExpenseLinesCompanion.insert(
              id: 'el-4',
              expenseVoucherId: 'ev-3',
              category: 'officeRent',
              amountPaisa: 5000000, // 50,000 PKR
              notes: const Value('Monthly yard lease'),
            ),
          );
      await db
          .into(db.expenseLines)
          .insert(
            ExpenseLinesCompanion.insert(
              id: 'el-5',
              expenseVoucherId: 'ev-3',
              category: 'utilities',
              amountPaisa: 1000000, // 10,000 PKR
              notes: const Value('Electricity bill'),
            ),
          );
      await db
          .into(db.expenseLines)
          .insert(
            ExpenseLinesCompanion.insert(
              id: 'el-6',
              expenseVoucherId: 'ev-3',
              category: 'teaRefreshment',
              amountPaisa: 500000, // 5,000 PKR
              notes: const Value('Kitchen & driver refreshment'),
            ),
          );

      // --- EXPENSE VOUCHER 4: Pre-window General Expense ---
      // Date: 2026-09-25, Total: 15,000 PKR
      await db
          .into(db.expenseVouchers)
          .insert(
            ExpenseVouchersCompanion.insert(
              id: 'ev-4',
              operationId: 'op-exp-4',
              dealerId: 'dealer-1',
              accountId: Value(bankAccountId.value),
              totalAmountPaisa: 1500000,
              expenseDate: '2026-09-25',
              description: const Value('September Office Supplies'),
              createdAt: DateTime(2026, 9, 25),
            ),
          );
      await db
          .into(db.expenseLines)
          .insert(
            ExpenseLinesCompanion.insert(
              id: 'el-7',
              expenseVoucherId: 'ev-4',
              category: 'generalOverhead',
              amountPaisa: 1500000,
              notes: const Value('Stationery and printer ink'),
            ),
          );

      // --- OWNER DRAWINGS (Equity reduction, strictly excluded from operating costs) ---
      // Date: 2026-10-15, Amount: 35,000 PKR
      await db
          .into(db.ownerDrawings)
          .insert(
            OwnerDrawingsCompanion.insert(
              id: 'draw-1',
              operationId: 'op-draw-1',
              dealerId: 'dealer-1',
              accountId: bankAccountId.value,
              amountPaisa: 3500000, // 35,000 PKR
              drawingDate: '2026-10-15',
              notes: const Value('Owner household drawing'),
              createdAt: DateTime(2026, 10, 15),
            ),
          );
    });

    tearDown(() async {
      await db.close();
    });

    test('getExpenseReport segregates direct landed costs vs general overhead without double counting', () async {
      final report = await service.getExpenseReport(
        const ExpenseReportFilter(
          fromDate: BusinessDate(2026, 10, 1),
          toDate: BusinessDate(2026, 10, 31),
        ),
      );

      final summary = report.summary;
      final items = report.items;

      // In October: 3 direct lines (el-1, el-2, el-3) + 3 general lines (el-4, el-5, el-6) = 6 itemized lines
      expect(items.length, 6);
      expect(summary.totalLineCount, 6);
      expect(summary.totalVouchersCount, 3); // ev-1, ev-2, ev-3

      // Direct costs: 40k + 25k + 5k = 70,000 PKR
      expect(summary.totalDirectExpenses.inRupees, 70000.0);

      // General overhead: 50k + 10k + 5k = 65,000 PKR
      expect(summary.totalGeneralExpenses.inRupees, 65000.0);

      // Total Operational Expenses: 70k + 65k = 135,000 PKR (zero double-counting of vouchers vs lines)
      expect(summary.totalExpenses.inRupees, 135000.0);

      // Ratios
      expect(summary.directExpensesRatio, closeTo(51.85, 0.05));
      expect(summary.generalExpensesRatio, closeTo(48.15, 0.05));

      // Accounting classification distinction:
      // Deal 1 is completed: 40k is recognized into Landed COGS
      expect(summary.recognizedCogsDirectTotal.inRupees, 40000.0);

      // Deal 2 is unsold: 30k (25k + 5k) is capitalized in Virtual Inventory
      expect(summary.capitalizedInventoryDirectTotal.inRupees, 30000.0);

      // CT-074 Hard Invariant: Owner drawings are strictly EXCLUDED from total expenses
      expect(summary.ownerDrawingsExcludedTotal.inRupees, 35000.0);
    });

    test(
      'getExpenseReport respects date filtering on expense recognition date',
      () async {
        // All-time query includes pre-window September voucher (15,000 PKR)
        final allTimeReport = await service.getExpenseReport();
        expect(allTimeReport.items.length, 7);
        expect(
          allTimeReport.summary.totalExpenses.inRupees,
          150000.0,
        ); // 135k + 15k
      },
    );

    test(
      'getExpenseReport respects type filter for direct only vs general only',
      () async {
        // Direct only filter
        final directReport = await service.getExpenseReport(
          const ExpenseReportFilter(
            fromDate: BusinessDate(2026, 10, 1),
            toDate: BusinessDate(2026, 10, 31),
            typeFilter: 'direct',
          ),
        );

        expect(directReport.items.length, 3);
        expect(directReport.items.every((i) => i.isDirect), isTrue);
        expect(directReport.summary.totalExpenses.inRupees, 70000.0);

        // General only filter
        final generalReport = await service.getExpenseReport(
          const ExpenseReportFilter(
            fromDate: BusinessDate(2026, 10, 1),
            toDate: BusinessDate(2026, 10, 31),
            typeFilter: 'general',
          ),
        );

        expect(generalReport.items.length, 3);
        expect(generalReport.items.every((i) => !i.isDirect), isTrue);
        expect(generalReport.summary.totalExpenses.inRupees, 65000.0);
      },
    );

    test('generateCsvReport produces valid CSV with correct aggregates and itemized breakdown', () async {
      final report = await service.getExpenseReport(
        const ExpenseReportFilter(
          fromDate: BusinessDate(2026, 10, 1),
          toDate: BusinessDate(2026, 10, 31),
        ),
      );

      final csv = service.generateCsvReport(
        items: report.items,
        summary: report.summary,
        dealerName: 'Afridi Coal Traders',
      );

      expect(csv, contains('AUTHORITATIVE EXPENSE REPORT (CT-074)'));
      expect(csv, contains('Total Operational Expenses,135000'));
      expect(csv, contains('Total Direct Landed Costs,70000'));
      expect(csv, contains('Total General Operating Overhead,65000'));
      expect(csv, contains('Owner Drawings Excluded (Equity Draw),35000'));
      expect(csv, contains('Freight / Transport'));
      expect(csv, contains('Office Rent'));
      expect(csv, contains('D-001'));
      expect(csv, contains('D-002'));
    });

    test(
      'generatePdfReport produces non-empty PDF bytes with dealer branding',
      () async {
        final report = await service.getExpenseReport(
          const ExpenseReportFilter(
            fromDate: BusinessDate(2026, 10, 1),
            toDate: BusinessDate(2026, 10, 31),
          ),
        );

        final profile = DealerProfile(
          id: 'dealer-1',
          businessName: 'Afridi Coal & Logistics',
          contactPhone: '0300-9999999',
          address: 'Peshawar',
          createdAt: DateTime(2026, 1, 1),
          updatedAt: DateTime(2026, 1, 1),
        );

        final pdfBytes = await service.generatePdfReport(
          items: report.items,
          summary: report.summary,
          profile: profile,
          fromDate: const BusinessDate(2026, 10, 1),
          toDate: const BusinessDate(2026, 10, 31),
        );

        expect(pdfBytes, isNotEmpty);
        expect(pdfBytes.length, greaterThan(1000));
        // PDF header magic bytes %PDF-
        expect(String.fromCharCodes(pdfBytes.take(5)), '%PDF-');
      },
    );
  });
}
