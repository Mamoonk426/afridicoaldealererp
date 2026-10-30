import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/core/accounting/journal_draft.dart';
import 'package:afridicoaldealererp/core/accounting/projections_service.dart';
import 'package:afridicoaldealererp/core/database/app_database.dart';
import 'package:afridicoaldealererp/core/database/unit_of_work.dart';
import 'package:afridicoaldealererp/core/errors/app_failure.dart';
import 'package:afridicoaldealererp/core/identity/identifiers.dart';
import 'package:afridicoaldealererp/core/identity/operation_dedup_service.dart';
import 'package:afridicoaldealererp/core/identity/uuid_service.dart';
import 'package:afridicoaldealererp/core/types/business_date.dart';
import 'package:afridicoaldealererp/core/types/pkr_amount.dart';
import 'package:afridicoaldealererp/features/deals/models/deal_status.dart';
import 'package:afridicoaldealererp/features/payments/models/make_payment_draft.dart';
import 'package:afridicoaldealererp/features/payments/models/payment_voucher_type.dart';
import 'package:afridicoaldealererp/features/payments/services/payment_service.dart';

void main() {
  group('PaymentService Make Payment Voucher Unit Tests (CT-045)', () {
    late AppDatabase db;
    late UuidService uuidService;
    late UnitOfWork uow;
    late PaymentService paymentService;
    late ProjectionsService projections;

    final accountId = AccountId('11111111-1111-4111-8111-111111111111');
    final supplierPartyId = PartyId('22222222-2222-4222-8222-222222222222');
    final dealId = DealId('33333333-3333-4333-8333-333333333333');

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

      final now = DateTime(2026, 10, 25);

      // Seed bank account
      await db
          .into(db.bankAccounts)
          .insert(
            BankAccountsCompanion.insert(
              id: accountId.value,
              dealerId: 'dealer-1',
              accountType: 'BANK',
              accountLabel: 'Meezan Bank - Main Operations',
              bankName: const Value('Meezan Bank'),
              accountNumber: const Value('0101-01020304'),
              createdAt: now,
            ),
          );

      // Seed supplier party
      await db
          .into(db.parties)
          .insert(
            PartiesCompanion.insert(
              id: supplierPartyId.value,
              dealerId: 'dealer-1',
              name: 'Balochistan Mining Corp',
              normalizedName: 'balochistan mining corp',
              isSupplier: const Value(true),
              createdAt: now,
              updatedAt: now,
            ),
          );

      // Seed a completed deal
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

      // Deposit Rs 1,000,000 into the bank account via opening journal so funds are available
      final depositEntry = JournalEntryDraft(
        memo: 'Opening balance capital injection',
        lines: [
          JournalLineDraft.debit(
            accountId: accountId,
            accountType: AccountType.asset,
            amount: PkrAmount.fromRupees(1000000), // Rs 1,000,000
          ),
          JournalLineDraft.credit(
            accountType: AccountType.equity,
            amount: PkrAmount.fromRupees(1000000),
          ),
        ],
      );
      await uow.executeCommand(
        operationId: uuidService.generateOperationId(),
        aggregateType: 'account',
        aggregateId: accountId.value,
        eventType: 'OPENING_BALANCE_ACCOUNT',
        accountingDate: BusinessDate(2026, 10, 25),
        journalEntry: depositEntry,
        payload: {},
        action: (_) async {},
      );

      // Record a supplier purchase payable of Rs 800,000 against supplierPartyId
      // (Dr. Virtual Inventory Rs 800,000, Cr. Supplier Payable Rs 800,000)
      final purchaseEntry = JournalEntryDraft(
        memo: 'Coal purchase obligation',
        lines: [
          JournalLineDraft.debit(
            accountType: AccountType.asset,
            amount: PkrAmount.fromRupees(800000),
          ),
          JournalLineDraft.credit(
            partyId: supplierPartyId,
            accountType: AccountType.liability,
            amount: PkrAmount.fromRupees(800000),
          ),
        ],
      );
      await uow.executeCommand(
        operationId: uuidService.generateOperationId(),
        aggregateType: 'purchase',
        aggregateId: supplierPartyId.value,
        eventType: 'PURCHASE_COMMITTED',
        accountingDate: BusinessDate(2026, 10, 25),
        journalEntry: purchaseEntry,
        payload: {},
        action: (_) async {},
      );
    });

    tearDown(() async {
      await db.close();
    });

    test('posts valid make payment voucher and balanced journal when funds are sufficient', () async {
      // Available funds in bank account: Rs 1,000,000
      // Supplier payable balance: -800,000 (-80,000,000 paisa)
      var accountBal = await projections.getAccountBalance(accountId);
      expect(accountBal.currentBalance.paisa, equals(100000000));

      var partyBal = await projections.getPartyBalance(supplierPartyId);
      expect(
        partyBal.signedNetBalance.paisa,
        equals(-80000000),
      ); // Payable to supplier

      final draft = MakePaymentDraft(
        accountId: accountId,
        partyId: supplierPartyId,
        dealId: dealId,
        amount: PkrAmount.fromRupees(500000), // Pay Rs 500,000
        paymentDate: BusinessDate(2026, 10, 27),
        notes: 'Crossed Cheque #492810',
      );

      final voucher = await paymentService.postMakePaymentVoucher(draft: draft);

      expect(voucher.id.value, isNotEmpty);
      expect(voucher.voucherType, equals(PaymentVoucherType.partyPaymentMade));
      expect(voucher.amount.paisa, equals(50000000));
      expect(voucher.dealId, equals(dealId));
      expect(voucher.notes, equals('Crossed Cheque #492810'));

      // 1. Verify journal entry created and balanced
      final journalEntries =
          await (db.select(db.journalEntries)..where(
                (e) => e.operationId.equals(
                  voucher.operationId.value.toLowerCase(),
                ),
              ))
              .get();
      expect(journalEntries, hasLength(1));

      // 2. Verify journal lines: Debit Party (Party Net +), Credit Account (Asset -)
      final lines = await (db.select(
        db.journalLines,
      )..where((l) => l.entryId.equals(journalEntries.first.id))).get();
      expect(lines, hasLength(2));

      final debitLine = lines.firstWhere((l) => l.debitPaisa > 0);
      expect(debitLine.partyId, equals(supplierPartyId.value));
      expect(debitLine.debitPaisa, equals(50000000));
      expect(debitLine.creditPaisa, equals(0));

      final creditLine = lines.firstWhere((l) => l.creditPaisa > 0);
      expect(creditLine.accountId, equals(accountId.value));
      expect(creditLine.creditPaisa, equals(50000000));
      expect(creditLine.debitPaisa, equals(0));

      // 3. Verify Account balance decreased by Rs 500,000 (from 1,000,000 to 500,000)
      accountBal = await projections.getAccountBalance(accountId);
      expect(accountBal.currentBalance.paisa, equals(50000000));

      // 4. Verify Party signed balance increased by Rs 500,000 (from -800,000 to -300,000)
      partyBal = await projections.getPartyBalance(supplierPartyId);
      expect(partyBal.signedNetBalance.paisa, equals(-30000000));

      // 5. Verify Outbox sync event recorded atomically
      final outboxEvents =
          await (db.select(db.syncOutbox)..where(
                (o) => o.operationId.equals(
                  voucher.operationId.value.toLowerCase(),
                ),
              ))
              .get();
      expect(outboxEvents, hasLength(1));
      expect(outboxEvents.first.aggregateType, equals('payment_voucher'));
    });

    test('STRICT INSUFFICIENT FUNDS CHECK: blocks posting when account balance < amount (CT-045)', () async {
      // Available funds: Rs 1,000,000
      // Requesting: Rs 1,500,000
      final overDraft = MakePaymentDraft(
        accountId: accountId,
        partyId: supplierPartyId,
        amount: PkrAmount.fromRupees(1500000), // Exceeds available funds
        paymentDate: BusinessDate(2026, 10, 27),
      );

      expect(
        () => paymentService.postMakePaymentVoucher(draft: overDraft),
        throwsA(
          isA<InsufficientFundsFailure>()
              .having(
                (e) => e.availableFunds.paisa,
                'availableFunds',
                equals(100000000),
              )
              .having(
                (e) => e.requestedAmount.paisa,
                'requestedAmount',
                equals(150000000),
              ),
        ),
      );

      // Verify ZERO changes to database:
      // Account balance remains 1,000,000
      final accountBal = await projections.getAccountBalance(accountId);
      expect(accountBal.currentBalance.paisa, equals(100000000));

      // Party balance remains -800,000
      final partyBal = await projections.getPartyBalance(supplierPartyId);
      expect(partyBal.signedNetBalance.paisa, equals(-80000000));

      // Zero new vouchers inserted
      final vouchers = await db.select(db.paymentVouchers).get();
      expect(vouchers, isEmpty);
    });

    test('missing deal reference (FN-04) updates party and account but leaves deal untouched', () async {
      final initialDeal = await (db.select(
        db.deals,
      )..where((d) => d.id.equals(dealId.value))).getSingle();
      expect(initialDeal.status, equals(DealStatus.completed.name));

      final unreferencedDraft = MakePaymentDraft(
        accountId: accountId,
        partyId: supplierPartyId,
        dealId: null, // OMITTED DEAL REFERENCE
        amount: PkrAmount.fromRupees(200000),
        paymentDate: BusinessDate(2026, 10, 27),
      );

      final voucher = await paymentService.postMakePaymentVoucher(
        draft: unreferencedDraft,
      );
      expect(voucher.hasDealReference, isFalse);
      expect(voucher.dealId, isNull);

      // Deal status is completely untouched
      final dealAfter = await (db.select(
        db.deals,
      )..where((d) => d.id.equals(dealId.value))).getSingle();
      expect(dealAfter.status, equals(DealStatus.completed.name));

      // Party balance updated from -800,000 to -600,000
      final partyBal = await projections.getPartyBalance(supplierPartyId);
      expect(partyBal.signedNetBalance.paisa, equals(-60000000));
    });

    test(
      'supports supplier advance payment beyond current payable (FN-08)',
      () async {
        // Current payable is Rs 800,000. Dealer pays Rs 900,000 from available 1,000,000.
        final advanceDraft = MakePaymentDraft(
          accountId: accountId,
          partyId: supplierPartyId,
          amount: PkrAmount.fromRupees(900000),
          paymentDate: BusinessDate(2026, 10, 27),
          notes: 'Advance against upcoming coal dispatch',
        );

        final voucher = await paymentService.postMakePaymentVoucher(
          draft: advanceDraft,
        );
        expect(voucher.amount.paisa, equals(90000000));

        // Party balance moves from -800,000 to +100,000 (advance receivable from supplier)
        final partyBal = await projections.getPartyBalance(supplierPartyId);
        expect(partyBal.signedNetBalance.paisa, equals(10000000));
        expect(partyBal.isReceivable, isTrue);
      },
    );

    test('rejects non-positive payment amounts', () async {
      final zeroDraft = MakePaymentDraft(
        accountId: accountId,
        partyId: supplierPartyId,
        amount: PkrAmount.zero(),
        paymentDate: BusinessDate(2026, 10, 27),
      );

      expect(
        () => paymentService.postMakePaymentVoucher(draft: zeroDraft),
        throwsA(
          isA<ValidationFailure>().having(
            (e) => e.message,
            'message',
            contains('greater than zero'),
          ),
        ),
      );
    });

    test('rejects payment for archived account or party', () async {
      // Archive account
      await (db.update(db.bankAccounts)
            ..where((a) => a.id.equals(accountId.value)))
          .write(BankAccountsCompanion(archivedAt: Value(DateTime.now())));

      final draft = MakePaymentDraft(
        accountId: accountId,
        partyId: supplierPartyId,
        amount: PkrAmount.fromRupees(100000),
        paymentDate: BusinessDate(2026, 10, 27),
      );

      expect(
        () => paymentService.postMakePaymentVoucher(draft: draft),
        throwsA(
          isA<ValidationFailure>().having(
            (e) => e.message,
            'message',
            contains('archived account'),
          ),
        ),
      );
    });

    test('enforces idempotency: duplicate operationId is blocked', () async {
      final opId = uuidService.generateOperationId();

      final draft = MakePaymentDraft(
        accountId: accountId,
        partyId: supplierPartyId,
        amount: PkrAmount.fromRupees(100000),
        paymentDate: BusinessDate(2026, 10, 27),
      );

      // First run succeeds
      await paymentService.postMakePaymentVoucher(
        draft: draft,
        operationId: opId,
      );

      // Duplicate run with same opId throws DuplicateOperationException
      expect(
        () => paymentService.postMakePaymentVoucher(
          draft: draft,
          operationId: opId,
        ),
        throwsA(isA<DuplicateOperationException>()),
      );
    });
  });
}
