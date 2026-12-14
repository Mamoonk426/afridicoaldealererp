import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/core/database/app_database.dart'
    hide DealerProfile;
import 'package:afridicoaldealererp/core/identity/identifiers.dart';
import 'package:afridicoaldealererp/core/types/business_date.dart';
import 'package:afridicoaldealererp/features/reports/models/bank_cash_report_models.dart';
import 'package:afridicoaldealererp/features/reports/services/bank_cash_report_service.dart';
import 'package:afridicoaldealererp/features/settings/models/dealer_profile.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  group('BankCashReportService Unit Tests (CT-073)', () {
    late AppDatabase db;
    late BankCashReportService service;

    final cashAccountId = AccountId('11111111-1111-4111-8111-111111111111');
    final meezanBankAccountId = AccountId(
      '22222222-2222-4222-8222-222222222222',
    );
    final customerId = PartyId('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa');
    final supplierId = PartyId('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb');
    final deal1Id = DealId('dddddddd-dddd-4ddd-8ddd-dddddddddddd');

    setUp(() async {
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
      db = AppDatabase.forTesting(NativeDatabase.memory());
      service = BankCashReportService(db: db);

      final now = DateTime(2026, 10, 20);

      // Seed Owned Accounts: Cash in Hand & Meezan Bank
      await db
          .into(db.bankAccounts)
          .insert(
            BankAccountsCompanion.insert(
              id: cashAccountId.value,
              dealerId: 'dealer-1',
              accountType: 'CASH',
              accountLabel: 'Cash in Hand',
              isSystemCash: const Value(true),
              createdAt: now,
            ),
          );

      await db
          .into(db.bankAccounts)
          .insert(
            BankAccountsCompanion.insert(
              id: meezanBankAccountId.value,
              dealerId: 'dealer-1',
              accountType: 'BANK',
              accountLabel: 'Meezan Current',
              bankName: const Value('Meezan Bank Ltd'),
              accountNumber: const Value('0102030405'),
              createdAt: now,
            ),
          );

      // Seed Parties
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

      await db
          .into(db.parties)
          .insert(
            PartiesCompanion.insert(
              id: supplierId.value,
              dealerId: 'dealer-1',
              name: 'Quetta Mining Co',
              normalizedName: 'quetta mining co',
              isSupplier: const Value(true),
              createdAt: now,
              updatedAt: now,
            ),
          );

      // Seed Deal
      await db
          .into(db.deals)
          .insert(
            DealsCompanion.insert(
              id: deal1Id.value,
              dealerId: 'dealer-1',
              dealNumber: 'D-001',
              devicePrefix: 'DSK',
              localSequence: 1,
              status: 'completed',
              createdAt: now,
              updatedAt: now,
            ),
          );

      // --- TRANSACTIONS SETUP ---

      // Transaction 1 (Opening Window: 2026-09-15):
      // Opening Capital Deposit into Meezan Bank: 500,000 PKR (Debit to Bank)
      await db
          .into(db.journalEntries)
          .insert(
            JournalEntriesCompanion.insert(
              id: 'entry-open-1',
              operationId: 'op-open-1',
              accountingDate: '2026-09-15',
              memo: const Value('Opening Capital Deposit'),
              createdAt: DateTime(2026, 9, 15),
            ),
          );
      await db
          .into(db.journalLines)
          .insert(
            JournalLinesCompanion.insert(
              id: 'line-open-1',
              entryId: 'entry-open-1',
              accountId: Value(meezanBankAccountId.value),
              accountType: 'asset',
              debitPaisa: const Value(50000000), // 500,000 PKR
              creditPaisa: const Value(0),
              memo: const Value('Initial Capital Inflow'),
            ),
          );

      // Transaction 2 (Opening Window: 2026-09-20):
      // Customer Receipt into Meezan Bank: 200,000 PKR (Debit to Bank)
      await db
          .into(db.paymentVouchers)
          .insert(
            PaymentVouchersCompanion.insert(
              id: 'pv-rec-1',
              operationId: 'op-rec-1',
              dealerId: 'dealer-1',
              voucherType: 'party_receipt_received',
              accountId: meezanBankAccountId.value,
              partyId: Value(customerId.value),
              dealId: Value(deal1Id.value),
              amountPaisa: 20000000,
              paymentDate: '2026-09-20',
              createdAt: DateTime(2026, 9, 20),
            ),
          );
      await db
          .into(db.journalEntries)
          .insert(
            JournalEntriesCompanion.insert(
              id: 'entry-rec-1',
              operationId: 'op-rec-1',
              accountingDate: '2026-09-20',
              memo: const Value('Customer Advance Deposit D-001'),
              createdAt: DateTime(2026, 9, 20),
            ),
          );
      await db
          .into(db.journalLines)
          .insert(
            JournalLinesCompanion.insert(
              id: 'line-rec-1a',
              entryId: 'entry-rec-1',
              accountId: Value(meezanBankAccountId.value),
              partyId: Value(customerId.value),
              accountType: 'asset',
              debitPaisa: const Value(20000000), // 200,000 PKR
              creditPaisa: const Value(0),
              memo: const Value('Bank Deposit Received'),
            ),
          );

      // Transaction 3 (In-Window: 2026-10-05):
      // Supplier Payment Made from Meezan Bank: 150,000 PKR (Credit to Bank)
      await db
          .into(db.paymentVouchers)
          .insert(
            PaymentVouchersCompanion.insert(
              id: 'pv-pay-1',
              operationId: 'op-pay-1',
              dealerId: 'dealer-1',
              voucherType: 'party_payment_made',
              accountId: meezanBankAccountId.value,
              partyId: Value(supplierId.value),
              dealId: Value(deal1Id.value),
              amountPaisa: 15000000,
              paymentDate: '2026-10-05',
              createdAt: DateTime(2026, 10, 5),
            ),
          );
      await db
          .into(db.journalEntries)
          .insert(
            JournalEntriesCompanion.insert(
              id: 'entry-pay-1',
              operationId: 'op-pay-1',
              accountingDate: '2026-10-05',
              memo: const Value('Cheque to Quetta Mining D-001'),
              createdAt: DateTime(2026, 10, 5),
            ),
          );
      await db
          .into(db.journalLines)
          .insert(
            JournalLinesCompanion.insert(
              id: 'line-pay-1a',
              entryId: 'entry-pay-1',
              accountId: Value(meezanBankAccountId.value),
              partyId: Value(supplierId.value),
              accountType: 'asset',
              debitPaisa: const Value(0),
              creditPaisa: const Value(15000000), // 150,000 PKR
              memo: const Value('Cheque Cleared to Supplier'),
            ),
          );

      // Transaction 4 (In-Window: 2026-10-10):
      // Internal Transfer: 100,000 PKR from Meezan Bank to Cash in Hand
      // Meezan Bank: Credit 100,000 PKR (Money Out)
      // Cash in Hand: Debit 100,000 PKR (Money In)
      await db
          .into(db.paymentVouchers)
          .insert(
            PaymentVouchersCompanion.insert(
              id: 'pv-xfer-1',
              operationId: 'op-xfer-1',
              dealerId: 'dealer-1',
              voucherType: 'internal_transfer',
              accountId: meezanBankAccountId.value,
              destinationAccountId: Value(cashAccountId.value),
              amountPaisa: 10000000,
              paymentDate: '2026-10-10',
              createdAt: DateTime(2026, 10, 10),
            ),
          );
      await db
          .into(db.journalEntries)
          .insert(
            JournalEntriesCompanion.insert(
              id: 'entry-xfer-1',
              operationId: 'op-xfer-1',
              accountingDate: '2026-10-10',
              memo: const Value('ATM Cash Withdrawal to Cash in Hand'),
              createdAt: DateTime(2026, 10, 10),
            ),
          );
      await db
          .into(db.journalLines)
          .insert(
            JournalLinesCompanion.insert(
              id: 'line-xfer-1a',
              entryId: 'entry-xfer-1',
              accountId: Value(meezanBankAccountId.value),
              accountType: 'asset',
              debitPaisa: const Value(0),
              creditPaisa: const Value(10000000), // 100,000 PKR out
              memo: const Value('Bank ATM Withdrawal Leg'),
            ),
          );
      await db
          .into(db.journalLines)
          .insert(
            JournalLinesCompanion.insert(
              id: 'line-xfer-1b',
              entryId: 'entry-xfer-1',
              accountId: Value(cashAccountId.value),
              accountType: 'asset',
              debitPaisa: const Value(10000000), // 100,000 PKR in
              creditPaisa: const Value(0),
              memo: const Value('Cash in Hand Inflow Leg'),
            ),
          );

      // Transaction 5 (In-Window: 2026-10-15):
      // Owner Drawing: 30,000 PKR from Cash in Hand (Credit to Cash)
      await db
          .into(db.ownerDrawings)
          .insert(
            OwnerDrawingsCompanion.insert(
              id: 'draw-1',
              operationId: 'op-draw-1',
              dealerId: 'dealer-1',
              accountId: cashAccountId.value,
              amountPaisa: 3000000,
              drawingDate: '2026-10-15',
              notes: const Value('Personal household withdrawal'),
              createdAt: DateTime(2026, 10, 15),
            ),
          );
      await db
          .into(db.journalEntries)
          .insert(
            JournalEntriesCompanion.insert(
              id: 'entry-draw-1',
              operationId: 'op-draw-1',
              accountingDate: '2026-10-15',
              memo: const Value('Owner Personal Drawing'),
              createdAt: DateTime(2026, 10, 15),
            ),
          );
      await db
          .into(db.journalLines)
          .insert(
            JournalLinesCompanion.insert(
              id: 'line-draw-1a',
              entryId: 'entry-draw-1',
              accountId: Value(cashAccountId.value),
              accountType: 'asset',
              debitPaisa: const Value(0),
              creditPaisa: const Value(3000000), // 30,000 PKR
              memo: const Value('Owner Cash Withdrawal'),
            ),
          );
    });

    tearDown(() async {
      await db.close();
    });

    test('getDetailedAccountStatement computes opening balance and in-window movements correctly', () async {
      // In-window for Meezan Bank: 2026-10-01 to 2026-10-31
      final report = await service.getDetailedAccountStatement(
        accountId: meezanBankAccountId,
        fromDate: const BusinessDate(2026, 10, 1),
        toDate: const BusinessDate(2026, 10, 31),
      );

      expect(report.account.accountLabel, 'Meezan Current');

      // Opening balance prior to Oct 1:
      // Capital 500,000 + Receipt 200,000 = 700,000 PKR
      expect(report.openingBalance.inRupees, 700000.0);

      // In-window movements:
      // Movement 1: Oct 5 Supplier Payment 150,000 PKR out
      // Movement 2: Oct 10 Internal Transfer 100,000 PKR out
      expect(report.movements.length, 2);

      final m1 = report.movements[0];
      expect(m1.accountingDate, '2026-10-05');
      expect(m1.movementType, BankCashMovementType.payment);
      expect(m1.moneyOut.inRupees, 150000.0);
      expect(m1.dealNumber, 'D-001');
      // Running balance: 700,000 - 150,000 = 550,000
      expect(m1.runningBalance.inRupees, 550000.0);

      final m2 = report.movements[1];
      expect(m2.accountingDate, '2026-10-10');
      expect(m2.movementType, BankCashMovementType.transferOut);
      expect(m2.moneyOut.inRupees, 100000.0);
      expect(m2.counterAccountLabel, 'Cash in Hand');
      // Running balance: 550,000 - 100,000 = 450,000
      expect(m2.runningBalance.inRupees, 450000.0);

      // Closing position
      expect(report.periodInflows.inRupees, 0.0);
      expect(report.periodOutflows.inRupees, 250000.0);
      expect(report.closingBalance.inRupees, 450000.0);
      expect(report.paymentsTotal.inRupees, 150000.0);
      expect(report.transfersOutTotal.inRupees, 100000.0);
    });

    test('getDetailedAccountStatement for Cash in Hand reflects transfer in and owner drawing', () async {
      final report = await service.getDetailedAccountStatement(
        accountId: cashAccountId,
        fromDate: const BusinessDate(2026, 10, 1),
        toDate: const BusinessDate(2026, 10, 31),
      );

      expect(report.account.accountLabel, 'Cash in Hand');
      expect(report.openingBalance.inRupees, 0.0);

      // In-window movements:
      // Movement 1: Oct 10 Transfer In 100,000 PKR
      // Movement 2: Oct 15 Owner Drawing 30,000 PKR
      expect(report.movements.length, 2);

      final m1 = report.movements[0];
      expect(m1.movementType, BankCashMovementType.transferIn);
      expect(m1.moneyIn.inRupees, 100000.0);
      expect(m1.runningBalance.inRupees, 100000.0);

      final m2 = report.movements[1];
      expect(m2.movementType, BankCashMovementType.ownerDrawing);
      expect(m2.moneyOut.inRupees, 30000.0);
      expect(m2.runningBalance.inRupees, 70000.0);

      expect(report.closingBalance.inRupees, 70000.0);
      expect(report.transfersInTotal.inRupees, 100000.0);
      expect(report.drawingsTotal.inRupees, 30000.0);
    });

    test('getDealershipLiquidFundsSummary reconciles cash + bank and isolates internal transfers and owner drawings', () async {
      final result = await service.getDealershipLiquidFundsSummary(
        const BankCashReportFilter(
          fromDate: BusinessDate(2026, 10, 1),
          toDate: BusinessDate(2026, 10, 31),
        ),
      );

      final summary = result.summary;
      final accounts = result.accounts;

      expect(accounts.length, 2);

      // Cash in Hand closing: 70,000 PKR
      final cash = accounts.firstWhere((a) => a.accountId == cashAccountId);
      expect(cash.closingBalance.inRupees, 70000.0);

      // Meezan Bank closing: 450,000 PKR
      final bank = accounts.firstWhere(
        (a) => a.accountId == meezanBankAccountId,
      );
      expect(bank.closingBalance.inRupees, 450000.0);

      // Total liquid funds = 70,000 + 450,000 = 520,000 PKR
      expect(summary.totalCashInHand.inRupees, 70000.0);
      expect(summary.totalBankBalances.inRupees, 450000.0);
      expect(summary.totalLiquidFunds.inRupees, 520000.0);

      // Audit invariants:
      // Internal transfers volume: 100,000 PKR
      expect(summary.periodInternalTransfersTotal.inRupees, 100000.0);

      // Owner drawings: 30,000 PKR
      expect(summary.periodOwnerDrawingsTotal.inRupees, 30000.0);

      // External Outflows: Supplier Payment (150,000) + Owner Drawing (30,000) = 180,000 PKR
      expect(summary.periodTotalOutflows.inRupees, 180000.0);
      expect(summary.periodTotalInflows.inRupees, 0.0);
      expect(summary.periodNetCashFlow.inRupees, -180000.0);
    });

    test('generateDetailedCsvReport and generateConsolidatedCsvReport produce valid CSV strings', () async {
      final report = await service.getDetailedAccountStatement(
        accountId: meezanBankAccountId,
      );

      final detailedCsv = service.generateDetailedCsvReport(
        report,
        dealerName: 'Afridi Coal Traders',
      );

      expect(
        detailedCsv,
        contains('AUTHORITATIVE BANK & CASH ACCOUNT STATEMENT'),
      );
      expect(detailedCsv, contains('Meezan Current'));
      expect(detailedCsv, contains('Opening Balance'));
      expect(detailedCsv, contains('Cheque to Quetta Mining D-001'));
      expect(detailedCsv, contains('CLOSING RECONCILED POSITION'));

      final allResult = await service.getDealershipLiquidFundsSummary();
      final consolidatedCsv = service.generateConsolidatedCsvReport(
        accounts: allResult.accounts,
        summary: allResult.summary,
        dealerName: 'Afridi Coal Traders',
      );

      expect(
        consolidatedCsv,
        contains('CONSOLIDATED DEALERSHIP LIQUID FUNDS REPORT'),
      );
      expect(consolidatedCsv, contains('Total Liquid Funds (All Accounts)'));
      expect(consolidatedCsv, contains('Cash in Hand'));
      expect(consolidatedCsv, contains('Meezan Current'));
    });

    test('generateDetailedPdfReport produces non-empty PDF bytes with dealer branding', () async {
      final report = await service.getDetailedAccountStatement(
        accountId: meezanBankAccountId,
      );

      final profile = DealerProfile(
        id: 'dealer-1',
        businessName: 'Afridi Coal & Logistics',
        contactPhone: '0300-9999999',
        address: 'Peshawar',
        createdAt: DateTime(2026, 1, 1),
        updatedAt: DateTime(2026, 1, 1),
      );

      final pdfBytes = await service.generateDetailedPdfReport(
        report: report,
        profile: profile,
      );

      expect(pdfBytes, isNotEmpty);
      expect(pdfBytes.length, greaterThan(1000));
      // PDF header magic bytes %PDF-
      expect(String.fromCharCodes(pdfBytes.take(5)), '%PDF-');
    });
  });
}
