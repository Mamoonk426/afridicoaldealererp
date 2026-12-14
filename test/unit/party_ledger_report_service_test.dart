import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/pdf.dart';

import 'package:afridicoaldealererp/core/database/app_database.dart'
    hide DealerProfile;
import 'package:afridicoaldealererp/core/identity/identifiers.dart';
import 'package:afridicoaldealererp/core/types/business_date.dart';
import 'package:afridicoaldealererp/features/reports/models/party_ledger_report_models.dart';
import 'package:afridicoaldealererp/features/reports/services/party_ledger_report_service.dart';
import 'package:afridicoaldealererp/features/settings/models/dealer_profile.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  group('PartyLedgerReportService Unit Tests (CT-072)', () {
    late AppDatabase db;
    late PartyLedgerReportService service;

    final customerId = PartyId('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa');
    final supplierId = PartyId('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb');
    final settledPartyId = PartyId('cccccccc-cccc-4ccc-8ccc-cccccccccccc');
    final deal1Id = DealId('11111111-1111-4111-8111-111111111111');
    final deal2Id = DealId('22222222-2222-4222-8222-222222222222');
    final bankAccountId = AccountId('dddddddd-dddd-4ddd-8ddd-dddddddddddd');

    setUp(() async {
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
      db = AppDatabase.forTesting(NativeDatabase.memory());
      service = PartyLedgerReportService(db: db);

      final now = DateTime(2026, 10, 20);

      // Seed Parties
      await db
          .into(db.parties)
          .insert(
            PartiesCompanion.insert(
              id: customerId.value,
              dealerId: 'dealer-1',
              name: 'Fauji Cement Plant',
              normalizedName: 'fauji cement plant',
              phone: const Value('0300-1111111'),
              address: const Value('Rawalpindi'),
              isCustomer: const Value(true),
              isSupplier: const Value(false),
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
              phone: const Value('0300-2222222'),
              address: const Value('Quetta'),
              isCustomer: const Value(false),
              isSupplier: const Value(true),
              createdAt: now,
              updatedAt: now,
            ),
          );

      await db
          .into(db.parties)
          .insert(
            PartiesCompanion.insert(
              id: settledPartyId.value,
              dealerId: 'dealer-1',
              name: 'Settled Trader',
              normalizedName: 'settled trader',
              isCustomer: const Value(true),
              isSupplier: const Value(true),
              createdAt: now,
              updatedAt: now,
            ),
          );

      // Seed Deals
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

      await db
          .into(db.deals)
          .insert(
            DealsCompanion.insert(
              id: deal2Id.value,
              dealerId: 'dealer-1',
              dealNumber: 'D-002',
              devicePrefix: 'DSK',
              localSequence: 2,
              status: 'completed',
              createdAt: now,
              updatedAt: now,
            ),
          );

      // Seed Bank Accounts
      await db
          .into(db.bankAccounts)
          .insert(
            BankAccountsCompanion.insert(
              id: bankAccountId.value,
              dealerId: 'dealer-1',
              accountType: 'BANK',
              accountLabel: 'Meezan Current',
              accountNumber: const Value('1234567890'),
              createdAt: now,
            ),
          );

      // Seed Payment Vouchers linking deal to operation
      await db
          .into(db.paymentVouchers)
          .insert(
            PaymentVouchersCompanion.insert(
              id: 'pv-1',
              operationId: 'op-sale-1',
              dealerId: 'dealer-1',
              voucherType: 'party_receipt_received',
              accountId: bankAccountId.value,
              partyId: Value(customerId.value),
              dealId: Value(deal1Id.value),
              amountPaisa: 10000000,
              paymentDate: '2026-09-15',
              createdAt: DateTime(2026, 9, 15),
            ),
          );

      await db
          .into(db.paymentVouchers)
          .insert(
            PaymentVouchersCompanion.insert(
              id: 'pv-2',
              operationId: 'op-sale-2',
              dealerId: 'dealer-1',
              voucherType: 'party_receipt_received',
              accountId: bankAccountId.value,
              partyId: Value(customerId.value),
              dealId: Value(deal2Id.value),
              amountPaisa: 15000000,
              paymentDate: '2026-10-05',
              createdAt: DateTime(2026, 10, 5),
            ),
          );

      await db
          .into(db.paymentVouchers)
          .insert(
            PaymentVouchersCompanion.insert(
              id: 'pv-3',
              operationId: 'op-pur-1',
              dealerId: 'dealer-1',
              voucherType: 'party_payment_made',
              accountId: bankAccountId.value,
              partyId: Value(supplierId.value),
              dealId: Value(deal1Id.value),
              amountPaisa: 30000000,
              paymentDate: '2026-10-01',
              createdAt: DateTime(2026, 10, 1),
            ),
          );

      // Seed Journal Entries & Lines:
      // Transaction 1 (Opening Window: 2026-09-15):
      // Customer Sale #1 for 100,000 PKR (Debit to Customer)
      const entry1Id = 'entry-1';
      await db
          .into(db.journalEntries)
          .insert(
            JournalEntriesCompanion.insert(
              id: entry1Id,
              operationId: 'op-sale-1',
              accountingDate: '2026-09-15',
              memo: const Value('Coal Sale D-001'),
              createdAt: DateTime(2026, 9, 15),
            ),
          );
      await db
          .into(db.journalLines)
          .insert(
            JournalLinesCompanion.insert(
              id: 'line-1',
              entryId: entry1Id,
              accountId: Value(bankAccountId.value),
              partyId: Value(customerId.value),
              accountType: 'asset',
              debitPaisa: const Value(10000000), // 100,000 PKR
              creditPaisa: const Value(0),
              memo: const Value('Customer Receivable D-001'),
            ),
          );

      // Transaction 2 (Opening Window: 2026-09-20):
      // Customer Receipt #1 for 40,000 PKR (Credit to Customer)
      const entry2Id = 'entry-2';
      await db
          .into(db.journalEntries)
          .insert(
            JournalEntriesCompanion.insert(
              id: entry2Id,
              operationId: 'op-rec-1',
              accountingDate: '2026-09-20',
              memo: const Value('Customer Partial Receipt'),
              createdAt: DateTime(2026, 9, 20),
            ),
          );
      await db
          .into(db.journalLines)
          .insert(
            JournalLinesCompanion.insert(
              id: 'line-2',
              entryId: entry2Id,
              accountId: Value(bankAccountId.value),
              partyId: Value(customerId.value),
              accountType: 'asset',
              debitPaisa: const Value(0),
              creditPaisa: const Value(4000000), // 40,000 PKR
              memo: const Value('Bank Deposit Received'),
            ),
          );

      // Transaction 3 (In-Window: 2026-10-05):
      // Customer Sale #2 for 150,000 PKR (Debit to Customer)
      const entry3Id = 'entry-3';
      await db
          .into(db.journalEntries)
          .insert(
            JournalEntriesCompanion.insert(
              id: entry3Id,
              operationId: 'op-sale-2',
              accountingDate: '2026-10-05',
              memo: const Value('Coal Sale D-002'),
              createdAt: DateTime(2026, 10, 5),
            ),
          );
      await db
          .into(db.journalLines)
          .insert(
            JournalLinesCompanion.insert(
              id: 'line-3',
              entryId: entry3Id,
              accountId: Value(bankAccountId.value),
              partyId: Value(customerId.value),
              accountType: 'asset',
              debitPaisa: const Value(15000000), // 150,000 PKR
              creditPaisa: const Value(0),
              memo: const Value('Customer Receivable D-002'),
            ),
          );

      // Transaction 4 (In-Window: 2026-10-10):
      // Unreferenced Receipt from Customer for 50,000 PKR (Credit to Customer)
      const entry4Id = 'entry-4';
      await db
          .into(db.journalEntries)
          .insert(
            JournalEntriesCompanion.insert(
              id: entry4Id,
              operationId: 'op-unref-1',
              accountingDate: '2026-10-10',
              memo: const Value('Unreferenced Party On-Account Payment'),
              createdAt: DateTime(2026, 10, 10),
            ),
          );
      await db
          .into(db.journalLines)
          .insert(
            JournalLinesCompanion.insert(
              id: 'line-4',
              entryId: entry4Id,
              accountId: Value(bankAccountId.value),
              partyId: Value(customerId.value),
              accountType: 'asset',
              debitPaisa: const Value(0),
              creditPaisa: const Value(5000000), // 50,000 PKR
              memo: const Value('Direct Bank Transfer On Account'),
            ),
          );

      // Transaction 5 (Supplier Purchase: 2026-10-01):
      // Coal Purchase for 300,000 PKR (Credit to Supplier - payable)
      const entry5Id = 'entry-5';
      await db
          .into(db.journalEntries)
          .insert(
            JournalEntriesCompanion.insert(
              id: entry5Id,
              operationId: 'op-pur-1',
              accountingDate: '2026-10-01',
              memo: const Value('Coal Purchase D-001'),
              createdAt: DateTime(2026, 10, 1),
            ),
          );
      await db
          .into(db.journalLines)
          .insert(
            JournalLinesCompanion.insert(
              id: 'line-5',
              entryId: entry5Id,
              accountId: Value(bankAccountId.value),
              partyId: Value(supplierId.value),
              accountType: 'liability',
              debitPaisa: const Value(0),
              creditPaisa: const Value(30000000), // 300,000 PKR
              memo: const Value('Supplier Payable D-001'),
            ),
          );

      // Transaction 6 (Supplier Payment Made: 2026-10-12):
      // Payment to Supplier for 100,000 PKR (Debit to Supplier - reduces payable)
      const entry6Id = 'entry-6';
      await db
          .into(db.journalEntries)
          .insert(
            JournalEntriesCompanion.insert(
              id: entry6Id,
              operationId: 'op-sup-pay-1',
              accountingDate: '2026-10-12',
              memo: const Value('Payment to Quetta Mining D-001'),
              createdAt: DateTime(2026, 10, 12),
            ),
          );
      await db
          .into(db.journalLines)
          .insert(
            JournalLinesCompanion.insert(
              id: 'line-6',
              entryId: entry6Id,
              accountId: Value(bankAccountId.value),
              partyId: Value(supplierId.value),
              accountType: 'liability',
              debitPaisa: const Value(10000000), // 100,000 PKR
              creditPaisa: const Value(0),
              memo: const Value('Cheque Issued to Supplier'),
            ),
          );
    });

    tearDown(() async {
      await db.close();
    });

    test('getDetailedPartyLedger computes opening balance and in-window chronological running balance correctly', () async {
      final statement = await service.getDetailedPartyLedger(
        partyId: customerId,
        fromDate: const BusinessDate(2026, 10, 1),
        toDate: const BusinessDate(2026, 10, 31),
      );

      expect(statement, isNotNull);
      expect(statement.partyName, 'Fauji Cement Plant');

      // Opening balance: prior to Oct 1:
      // Sale 100,000 (+) - Receipt 40,000 (-) = +60,000 (Receivable)
      expect(statement.openingSignedBalance.inRupees, 60000.0);
      expect(statement.openingSignedBalance.isPositive, isTrue);

      // In-window entries: Entry 3 (Sale 150,000) and Entry 4 (Unreferenced receipt 50,000)
      expect(statement.entries.length, 2);

      // Line 1: Oct 5 Sale
      final line1 = statement.entries[0];
      expect(line1.accountingDate, '2026-10-05');
      expect(line1.debit.inRupees, 150000.0);
      expect(line1.credit.inRupees, 0.0);
      expect(line1.dealNumber, 'D-002');
      // Running balance: 60,000 + 150,000 = 210,000
      expect(line1.runningSignedBalance.inRupees, 210000.0);

      // Line 2: Oct 10 Unreferenced receipt
      final line2 = statement.entries[1];
      expect(line2.accountingDate, '2026-10-10');
      expect(line2.debit.inRupees, 0.0);
      expect(line2.credit.inRupees, 50000.0);
      expect(line2.dealNumber, isNull); // unreferenced
      // Running balance: 210,000 - 50,000 = 160,000
      expect(line2.runningSignedBalance.inRupees, 160000.0);

      // Summary
      expect(statement.periodDebits.inRupees, 150000.0);
      expect(statement.periodCredits.inRupees, 50000.0);
      expect(statement.closingSignedBalance.inRupees, 160000.0);
      expect(statement.closingSignedBalance.isPositive, isTrue);
    });

    test('getDetailedPartyLedger computes supplier payable signed balance as negative', () async {
      final statement = await service.getDetailedPartyLedger(
        partyId: supplierId,
        fromDate: const BusinessDate(2026, 10, 1),
        toDate: const BusinessDate(2026, 10, 31),
      );

      expect(statement, isNotNull);
      expect(statement.partyName, 'Quetta Mining Co');
      expect(statement.openingSignedBalance.inRupees, 0.0);

      // In-window: Purchase 300,000 (credit), Payment 100,000 (debit)
      expect(statement.entries.length, 2);

      // Line 1: Oct 1 Purchase
      final line1 = statement.entries[0];
      expect(line1.credit.inRupees, 300000.0);
      expect(line1.runningSignedBalance.inRupees, -300000.0);

      // Line 2: Oct 12 Payment
      final line2 = statement.entries[1];
      expect(line2.debit.inRupees, 100000.0);
      // Running balance: -300,000 + 100,000 = -200,000 (Payable to supplier)
      expect(line2.runningSignedBalance.inRupees, -200000.0);

      expect(statement.closingSignedBalance.inRupees, -200000.0);
      expect(statement.closingSignedBalance.isNegative, isTrue);
    });

    test('getAllPartiesSummary computes correct dealership receivables, payables, and net position', () async {
      final result = await service.getAllPartiesSummary();

      expect(result.items.length, 3);

      final customerItem = result.items.firstWhere(
        (i) => i.partyId == customerId,
      );
      final supplierItem = result.items.firstWhere(
        (i) => i.partyId == supplierId,
      );
      final settledItem = result.items.firstWhere(
        (i) => i.partyId == settledPartyId,
      );

      // Customer: 250,000 debits, 90,000 credits => +160,000 signed balance
      expect(customerItem.totalDebits.inRupees, 250000.0);
      expect(customerItem.totalCredits.inRupees, 90000.0);
      expect(customerItem.signedBalance.inRupees, 160000.0);
      expect(customerItem.signedBalance.isPositive, isTrue);

      // Supplier: 100,000 debits, 300,000 credits => -200,000 signed balance
      expect(supplierItem.totalDebits.inRupees, 100000.0);
      expect(supplierItem.totalCredits.inRupees, 300000.0);
      expect(supplierItem.signedBalance.inRupees, -200000.0);
      expect(supplierItem.signedBalance.isNegative, isTrue);

      // Settled trader: 0 debits, 0 credits => 0 signed balance
      expect(settledItem.signedBalance.inRupees, 0.0);

      // Dealership summary
      final summary = result.summary;
      expect(summary.totalPartiesCount, 3);
      expect(summary.totalReceivables.inRupees, 160000.0);
      expect(summary.totalPayables.inRupees, 200000.0);
      // Net Dealership Position: +160,000 - 200,000 = -40,000
      expect(summary.netDealershipPosition.inRupees, -40000.0);
      expect(summary.netDealershipPosition.isNegative, isTrue);
    });

    test('getAllPartiesSummary respects role and search filters', () async {
      // Role filter: customers only
      final customerOnlyResult = await service.getAllPartiesSummary(
        const PartyLedgerReportFilter(roleFilter: 'customer'),
      );
      expect(customerOnlyResult.items.length, 2); // Fauji + Settled

      // Text search: 'Quetta'
      final searchResult = await service.getAllPartiesSummary(
        const PartyLedgerReportFilter(searchQuery: 'Quetta'),
      );
      expect(searchResult.items.length, 1);
      expect(searchResult.items.first.partyName, 'Quetta Mining Co');
    });

    test('generateDetailedCsvReport and generateAllPartiesCsvReport produce valid CSV strings', () async {
      final statement = await service.getDetailedPartyLedger(
        partyId: customerId,
      );

      final statementCsv = service.generateDetailedCsvReport(statement);

      expect(statementCsv, contains('UNIFIED PARTY LEDGER STATEMENT'));
      expect(statementCsv, contains('Fauji Cement Plant'));
      expect(statementCsv, contains('Opening Balance'));
      expect(statementCsv, contains('Coal Sale D-001'));
      expect(statementCsv, contains('Unreferenced Party On-Account Payment'));
      expect(statementCsv, contains('CLOSING POSITION'));

      final allSummary = await service.getAllPartiesSummary();
      final summaryCsv = service.generateAllPartiesCsvReport(
        summary: allSummary.summary,
        items: allSummary.items,
      );

      expect(summaryCsv, contains('UNIFIED PARTY LEDGER DIRECTORY SUMMARY'));
      expect(summaryCsv, contains('Total Receivables'));
      expect(summaryCsv, contains('Quetta Mining Co'));
      expect(summaryCsv, contains('Fauji Cement Plant'));
    });

    test('generateDetailedPdfReport produces non-empty PDF bytes with dealer branding', () async {
      final statement = await service.getDetailedPartyLedger(
        partyId: customerId,
      );

      final dealerProfile = DealerProfile(
        id: 'dealer-1',
        businessName: 'Afridi Coal & Logistics',
        contactPhone: '0300-9999999',
        address: 'Peshawar',
        createdAt: DateTime(2026, 1, 1),
        updatedAt: DateTime(2026, 1, 1),
      );

      final pdfBytes = await service.generateDetailedPdfReport(
        statement: statement,
        profile: dealerProfile,
      );

      expect(pdfBytes, isNotEmpty);
      expect(pdfBytes.length, greaterThan(1000));
      // PDF header magic bytes %PDF-
      expect(String.fromCharCodes(pdfBytes.take(5)), '%PDF-');
    });

    test(
      'posted trade rows carry their own recorded MT and rate only',
      () async {
        const tradeDealId = '33333333-3333-4333-8333-333333333333';
        const tradeNumber = 'D-DSK-000003';
        final now = DateTime(2026, 10, 21);
        await db
            .into(db.deals)
            .insert(
              DealsCompanion.insert(
                id: tradeDealId,
                dealerId: 'dealer-1',
                dealNumber: tradeNumber,
                devicePrefix: 'DSK',
                localSequence: 3,
                status: 'completed',
                createdAt: now,
                updatedAt: now,
              ),
            );
        await db
            .into(db.purchases)
            .insert(
              PurchasesCompanion.insert(
                id: 'purchase-trade-3',
                dealId: tradeDealId,
                supplierPartyId: supplierId.value,
                purchaseDate: '2026-10-11',
                purchasedWeightKg: 40000,
                ratePaisaPerMt: 3000000,
                totalAmountPaisa: 120000000,
                status: 'posted',
                createdAt: now,
              ),
            );
        await db
            .into(db.sales)
            .insert(
              SalesCompanion.insert(
                id: 'sale-trade-3',
                dealId: tradeDealId,
                customerPartyId: customerId.value,
                saleDate: '2026-10-12',
                soldWeightKg: 39500,
                ratePaisaPerMt: 4200000,
                totalAmountPaisa: 165900000,
                status: 'finalized',
                paymentStatus: 'unpaid',
                createdAt: now,
              ),
            );
        await db
            .into(db.journalEntries)
            .insert(
              JournalEntriesCompanion.insert(
                id: 'entry-trade-purchase',
                operationId: 'op-trade-purchase',
                accountingDate: '2026-10-11',
                memo: const Value('Purchase confirmation: D-DSK-000003'),
                createdAt: now,
              ),
            );
        await db
            .into(db.journalLines)
            .insert(
              JournalLinesCompanion.insert(
                id: 'line-trade-purchase',
                entryId: 'entry-trade-purchase',
                partyId: Value(supplierId.value),
                accountType: 'liability',
                creditPaisa: const Value(120000000),
              ),
            );
        await db
            .into(db.journalEntries)
            .insert(
              JournalEntriesCompanion.insert(
                id: 'entry-trade-sale',
                operationId: 'op-trade-sale',
                accountingDate: '2026-10-12',
                memo: const Value('Sale finalization: D-DSK-000003'),
                createdAt: now,
              ),
            );
        await db
            .into(db.journalLines)
            .insert(
              JournalLinesCompanion.insert(
                id: 'line-trade-sale',
                entryId: 'entry-trade-sale',
                partyId: Value(customerId.value),
                accountType: 'asset',
                debitPaisa: const Value(165900000),
              ),
            );

        final journalCountBefore =
            (await db.select(db.journalEntries).get()).length;
        final lineCountBefore = (await db.select(db.journalLines).get()).length;
        final supplierLedger = await service.getDetailedPartyLedger(
          partyId: supplierId,
        );
        final purchase = supplierLedger.entries.singleWhere(
          (e) => e.operationId == 'op-trade-purchase',
        );
        expect(purchase.dealNumber, tradeNumber);
        expect(purchase.purchasedWeight?.inKg, 40000);
        expect(purchase.soldWeight, isNull);
        expect(purchase.ratePerMt?.paisaPerMt, 3000000);
        final payment = supplierLedger.entries.singleWhere(
          (e) => e.operationId == 'op-pur-1',
        );
        expect(payment.purchasedWeight, isNull);
        expect(payment.ratePerMt, isNull);

        final customerLedger = await service.getDetailedPartyLedger(
          partyId: customerId,
        );
        final sale = customerLedger.entries.singleWhere(
          (e) => e.operationId == 'op-trade-sale',
        );
        expect(sale.dealNumber, tradeNumber);
        expect(sale.soldWeight?.inKg, 39500);
        expect(sale.purchasedWeight, isNull);
        expect(sale.ratePerMt?.paisaPerMt, 4200000);
        final receipt = customerLedger.entries.singleWhere(
          (e) => e.operationId == 'op-rec-1',
        );
        expect(receipt.soldWeight, isNull);
        expect(receipt.ratePerMt, isNull);
        expect(
          (await db.select(db.journalEntries).get()).length,
          journalCountBefore,
        );
        expect(
          (await db.select(db.journalLines).get()).length,
          lineCountBefore,
        );
      },
    );

    test(
      'party ledger PDF fits a Letter page with long party details',
      () async {
        final original = await service.getDetailedPartyLedger(
          partyId: customerId,
        );
        final statement = PartyDetailedLedgerStatement(
          partyId: original.partyId,
          partyName:
              'Fauji Cement Plant and Regional Coal Procurement Department',
          phone: original.phone,
          address: List.filled(
            4,
            'Main Industrial Estate Road, Rawalpindi, Punjab',
          ).join(', '),
          isCustomer: original.isCustomer,
          isSupplier: original.isSupplier,
          openingSignedBalance: original.openingSignedBalance,
          entries: List.generate(
            35,
            (index) => original.entries[index % original.entries.length],
          ),
          periodDebits: original.periodDebits,
          periodCredits: original.periodCredits,
          closingSignedBalance: original.closingSignedBalance,
        );
        final profile = DealerProfile(
          id: 'dealer-1',
          businessName: 'Afridi Coal and Logistics Trading Company',
          contactPhone: '0300-9999999',
          address: 'Peshawar Industrial Estate and Regional Trading Office',
          createdAt: DateTime(2026, 1, 1),
          updatedAt: DateTime(2026, 1, 1),
        );

        final pdfBytes = await service.generateDetailedPdfReport(
          statement: statement,
          profile: profile,
          pageFormat: PdfPageFormat.letter.landscape,
        );
        expect(String.fromCharCodes(pdfBytes.take(5)), '%PDF-');
      },
    );
  });
}
