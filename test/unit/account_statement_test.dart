import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/core/accounting/journal_draft.dart';
import 'package:afridicoaldealererp/core/accounting/projections_service.dart';
import 'package:afridicoaldealererp/core/database/app_database.dart';
import 'package:afridicoaldealererp/core/database/unit_of_work.dart';
import 'package:afridicoaldealererp/core/identity/identifiers.dart';
import 'package:afridicoaldealererp/core/identity/uuid_service.dart';
import 'package:afridicoaldealererp/core/types/business_date.dart';
import 'package:afridicoaldealererp/core/types/pkr_amount.dart';
import 'package:afridicoaldealererp/features/deals/models/deal_status.dart';
import 'package:afridicoaldealererp/features/payments/models/internal_transfer_draft.dart';
import 'package:afridicoaldealererp/features/payments/models/make_payment_draft.dart';
import 'package:afridicoaldealererp/features/payments/models/owner_drawing_draft.dart';
import 'package:afridicoaldealererp/features/payments/models/receive_payment_draft.dart';
import 'package:afridicoaldealererp/features/payments/services/payment_service.dart';

void main() {
  group('CT-058: Bank & Cash Statement & Reconciled Balances', () {
    late AppDatabase db;
    late UuidService uuidService;
    late UnitOfWork uow;
    late ProjectionsService projections;
    late PaymentService paymentService;

    final account1Id = AccountId('11111111-1111-4111-8111-111111111111');
    final account2Id = AccountId('22222222-2222-4222-8222-222222222222');
    final customerId = PartyId('33333333-3333-4333-8333-333333333333');
    final supplierId = PartyId('44444444-4444-4444-8444-444444444444');
    final dealId = DealId('55555555-5555-4555-8555-555555555555');

    setUp(() async {
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
      db = AppDatabase.forTesting(NativeDatabase.memory());
      uuidService = const UuidService();
      uow = UnitOfWork(db: db, uuidService: uuidService);
      projections = ProjectionsService(db);
      paymentService = PaymentService(
        db: db,
        unitOfWork: uow,
        uuidService: uuidService,
        projectionsService: projections,
      );

      final now = DateTime(2026, 9, 1);

      // Seed Account 1 (Meezan Bank)
      await db
          .into(db.bankAccounts)
          .insert(
            BankAccountsCompanion.insert(
              id: account1Id.value,
              dealerId: 'dealer-1',
              accountType: 'BANK',
              accountLabel: 'Meezan Bank - Main Operations',
              bankName: const Value('Meezan Bank'),
              accountNumber: const Value('0101-01020304'),
              iban: const Value('PK00MEZN0001010102030401'),
              createdAt: now,
            ),
          );

      // Seed Account 2 (Cash in Hand)
      await db
          .into(db.bankAccounts)
          .insert(
            BankAccountsCompanion.insert(
              id: account2Id.value,
              dealerId: 'dealer-1',
              accountType: 'CASH',
              accountLabel: 'Cash in Hand',
              createdAt: now,
            ),
          );

      // Seed Customer
      await db
          .into(db.parties)
          .insert(
            PartiesCompanion.insert(
              id: customerId.value,
              dealerId: 'dealer-1',
              name: 'Fauji Cement Company',
              normalizedName: 'fauji cement company',
              isCustomer: const Value(true),
              createdAt: now,
              updatedAt: now,
            ),
          );

      // Seed Supplier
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

      // Seed Deal
      await db
          .into(db.deals)
          .insert(
            DealsCompanion.insert(
              id: dealId.value,
              dealerId: 'dealer-1',
              dealNumber: 'D-DSK-000001',
              devicePrefix: 'DSK',
              localSequence: 1,
              status: DealStatus.completed.name,
              createdAt: now,
              updatedAt: now,
            ),
          );
    });

    tearDown(() => db.close());

    test('empty statement has zero opening and closing balances', () async {
      final statement = await projections.getAccountStatement(account1Id);
      expect(statement.accountId, account1Id);
      expect(statement.openingBalance, const PkrAmount.zero());
      expect(statement.totalDebits, const PkrAmount.zero());
      expect(statement.totalCredits, const PkrAmount.zero());
      expect(statement.closingBalance, const PkrAmount.zero());
      expect(statement.entries, isEmpty);
      expect(statement.movementCount, 0);
    });

    test('statement accurately tracks receipts, payments, expenses and owner drawings', () async {
      // 1. Money In: Receive Payment from Customer (1,000,000 PKR)
      await paymentService.postReceivePaymentVoucher(
        draft: ReceivePaymentDraft(
          accountId: account1Id,
          partyId: customerId,
          amount: PkrAmount.fromRupees(1000000),
          paymentDate: const BusinessDate(2026, 10, 2),
          notes: 'Customer payment received via RTGS',
        ),
      );

      // 2. Money Out: Make Payment to Supplier (400,000 PKR)
      await paymentService.postMakePaymentVoucher(
        draft: MakePaymentDraft(
          accountId: account1Id,
          partyId: supplierId,
          amount: PkrAmount.fromRupees(400000),
          paymentDate: const BusinessDate(2026, 10, 5),
          notes: 'Supplier coal lot advance',
        ),
      );

      // 3. Money Out: Owner Drawing (100,000 PKR)
      await paymentService.postOwnerDrawingVoucher(
        draft: OwnerDrawingDraft(
          accountId: account1Id,
          amount: PkrAmount.fromRupees(100000),
          drawingDate: const BusinessDate(2026, 10, 8),
          notes: 'Owner personal withdrawal',
        ),
      );

      final statement = await projections.getAccountStatement(account1Id);

      expect(statement.openingBalance, const PkrAmount.zero());
      expect(statement.totalDebits, PkrAmount.fromRupees(1000000));
      expect(statement.totalCredits, PkrAmount.fromRupees(500000));
      expect(statement.closingBalance, PkrAmount.fromRupees(500000));
      expect(statement.entries, hasLength(3));

      // Entry 1: Receipt
      final e1 = statement.entries[0];
      expect(e1.accountingDate, '2026-10-02');
      expect(e1.isMoneyIn, isTrue);
      expect(e1.debit, PkrAmount.fromRupees(1000000));
      expect(e1.credit, const PkrAmount.zero());
      expect(e1.runningBalance, PkrAmount.fromRupees(1000000));
      expect(e1.partyId, customerId);
      expect(e1.partyName, 'Fauji Cement Company');

      // Entry 2: Payment
      final e2 = statement.entries[1];
      expect(e2.accountingDate, '2026-10-05');
      expect(e2.isMoneyOut, isTrue);
      expect(e2.debit, const PkrAmount.zero());
      expect(e2.credit, PkrAmount.fromRupees(400000));
      expect(e2.runningBalance, PkrAmount.fromRupees(600000));
      expect(e2.partyId, supplierId);
      expect(e2.partyName, 'Balochistan Mines Corp');

      // Entry 3: Owner Drawing
      final e3 = statement.entries[2];
      expect(e3.accountingDate, '2026-10-08');
      expect(e3.isMoneyOut, isTrue);
      expect(e3.credit, PkrAmount.fromRupees(100000));
      expect(e3.runningBalance, PkrAmount.fromRupees(500000));
    });

    test('internal transfer links source and destination accounts on both statements (CT-058 Acceptance)', () async {
      // 1. Initial fund in Account 1
      await paymentService.postReceivePaymentVoucher(
        draft: ReceivePaymentDraft(
          accountId: account1Id,
          partyId: customerId,
          amount: PkrAmount.fromRupees(500000),
          paymentDate: const BusinessDate(2026, 10, 1),
        ),
      );

      // 2. Transfer 200,000 PKR from Account 1 (Meezan) to Account 2 (Cash in Hand)
      await paymentService.postInternalTransferVoucher(
        draft: InternalTransferDraft(
          sourceAccountId: account1Id,
          destinationAccountId: account2Id,
          amount: PkrAmount.fromRupees(200000),
          transferDate: const BusinessDate(2026, 10, 3),
          notes: 'ATM Cash Withdrawal for site petty cash',
        ),
      );

      // Statement for Source Account (Account 1):
      final stmt1 = await projections.getAccountStatement(account1Id);
      expect(stmt1.closingBalance, PkrAmount.fromRupees(300000));
      final transferOutEntry = stmt1.entries.firstWhere((e) => e.isMoneyOut);
      expect(transferOutEntry.credit, PkrAmount.fromRupees(200000));
      expect(transferOutEntry.counterAccountId, account2Id);
      expect(transferOutEntry.counterAccountLabel, 'Cash in Hand');

      // Statement for Destination Account (Account 2):
      final stmt2 = await projections.getAccountStatement(account2Id);
      expect(stmt2.closingBalance, PkrAmount.fromRupees(200000));
      expect(stmt2.entries, hasLength(1));
      final transferInEntry = stmt2.entries.first;
      expect(transferInEntry.isMoneyIn, isTrue);
      expect(transferInEntry.debit, PkrAmount.fromRupees(200000));
      expect(transferInEntry.counterAccountId, account1Id);
      expect(
        transferInEntry.counterAccountLabel,
        'Meezan Bank - Main Operations',
      );
    });

    test(
      'date filtering computes accurate opening balance and bounded entries',
      () async {
        // 1. September deposit: 300,000 PKR
        await paymentService.postReceivePaymentVoucher(
          draft: ReceivePaymentDraft(
            accountId: account1Id,
            partyId: customerId,
            amount: PkrAmount.fromRupees(300000),
            paymentDate: const BusinessDate(2026, 9, 15),
          ),
        );

        // 2. September payment: 100,000 PKR
        await paymentService.postMakePaymentVoucher(
          draft: MakePaymentDraft(
            accountId: account1Id,
            partyId: supplierId,
            amount: PkrAmount.fromRupees(100000),
            paymentDate: const BusinessDate(2026, 9, 25),
          ),
        );

        // 3. October deposit: 500,000 PKR
        await paymentService.postReceivePaymentVoucher(
          draft: ReceivePaymentDraft(
            accountId: account1Id,
            partyId: customerId,
            amount: PkrAmount.fromRupees(500000),
            paymentDate: const BusinessDate(2026, 10, 5),
          ),
        );

        // 4. October payment: 150,000 PKR
        await paymentService.postMakePaymentVoucher(
          draft: MakePaymentDraft(
            accountId: account1Id,
            partyId: supplierId,
            amount: PkrAmount.fromRupees(150000),
            paymentDate: const BusinessDate(2026, 10, 20),
          ),
        );

        // 5. November deposit: 200,000 PKR
        await paymentService.postReceivePaymentVoucher(
          draft: ReceivePaymentDraft(
            accountId: account1Id,
            partyId: customerId,
            amount: PkrAmount.fromRupees(200000),
            paymentDate: const BusinessDate(2026, 11, 2),
          ),
        );

        // Query October statement (2026-10-01 to 2026-10-31)
        final octStatement = await projections.getAccountStatement(
          account1Id,
          fromDate: const BusinessDate(2026, 10, 1),
          toDate: const BusinessDate(2026, 10, 31),
        );

        // Opening balance prior to Oct 1 = 300,000 - 100,000 = 200,000 PKR
        expect(octStatement.openingBalance, PkrAmount.fromRupees(200000));

        // October total movements
        expect(octStatement.totalDebits, PkrAmount.fromRupees(500000));
        expect(octStatement.totalCredits, PkrAmount.fromRupees(150000));

        // Closing balance = 200,000 + 500,000 - 150,000 = 550,000 PKR
        expect(octStatement.closingBalance, PkrAmount.fromRupees(550000));

        // Exactly 2 transactions in October (September and November excluded)
        expect(octStatement.entries, hasLength(2));
        expect(octStatement.entries[0].accountingDate, '2026-10-05');
        expect(
          octStatement.entries[0].runningBalance,
          PkrAmount.fromRupees(700000),
        );
        expect(octStatement.entries[1].accountingDate, '2026-10-20');
        expect(
          octStatement.entries[1].runningBalance,
          PkrAmount.fromRupees(550000),
        );
      },
    );

    test('sales revenue never appears on statement or inflates bank cash balance (CT-058 Invariant)', () async {
      // Finalize a coal sale of 10,000,000 PKR without linked receipt
      // Dr. Customer Receivable
      // Cr. Sales Revenue
      final saleOp = uuidService.generateOperationId();
      await uow.executeCommand<void>(
        operationId: saleOp,
        aggregateType: 'deal',
        aggregateId: dealId.value,
        eventType: 'SALE_FINALIZED',
        accountingDate: const BusinessDate(2026, 10, 10),
        journalEntry: JournalEntryDraft(
          memo: 'Finalized Sale Deal D-DSK-000001',
          lines: [
            JournalLineDraft.debit(
              partyId: customerId,
              accountType: AccountType.asset,
              amount: PkrAmount.fromRupees(10000000),
            ),
            JournalLineDraft.credit(
              accountType: AccountType.revenue,
              amount: PkrAmount.fromRupees(10000000),
            ),
          ],
        ),
        payload: const {},
        action: (_) async {},
      );

      // Bank statement must remain strictly empty with 0 balance
      final statement = await projections.getAccountStatement(account1Id);
      expect(statement.openingBalance, const PkrAmount.zero());
      expect(statement.closingBalance, const PkrAmount.zero());
      expect(statement.entries, isEmpty);
    });
  });
}
