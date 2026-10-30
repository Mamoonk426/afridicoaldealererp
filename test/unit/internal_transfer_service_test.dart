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
import 'package:afridicoaldealererp/features/payments/models/internal_transfer_draft.dart';
import 'package:afridicoaldealererp/features/payments/models/payment_voucher_type.dart';
import 'package:afridicoaldealererp/features/payments/services/payment_service.dart';

void main() {
  group('CT-050: Internal Account Transfers Unit Tests', () {
    late AppDatabase db;
    late UuidService uuidService;
    late UnitOfWork uow;
    late PaymentService paymentService;
    late ProjectionsService projections;

    final accountA = AccountId(
      '11111111-1111-4111-8111-111111111111',
    ); // Meezan Bank
    final accountB = AccountId(
      '22222222-2222-4222-8222-222222222222',
    ); // Cash in Hand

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

      // Seed bank account A (Meezan Bank)
      await db
          .into(db.bankAccounts)
          .insert(
            BankAccountsCompanion.insert(
              id: accountA.value,
              dealerId: 'dealer-1',
              accountType: 'BANK',
              accountLabel: 'Meezan Bank Operations',
              bankName: const Value('Meezan Bank'),
              accountNumber: const Value('0101-01020304'),
              createdAt: now,
            ),
          );

      // Seed cash account B (Cash in Hand)
      await db
          .into(db.bankAccounts)
          .insert(
            BankAccountsCompanion.insert(
              id: accountB.value,
              dealerId: 'dealer-1',
              accountType: 'CASH',
              accountLabel: 'Cash in Hand (Safe)',
              createdAt: now,
            ),
          );

      // Fund Account A with Rs 1,000,000 and Account B with Rs 200,000
      await uow.executeCommand(
        operationId: uuidService.generateOperationId(),
        aggregateType: 'account',
        aggregateId: accountA.value,
        eventType: 'OPENING_BALANCE_ACCOUNT',
        accountingDate: BusinessDate(2026, 10, 25),
        journalEntry: JournalEntryDraft(
          memo: 'Capital injection Account A & B',
          lines: [
            JournalLineDraft.debit(
              accountId: accountA,
              accountType: AccountType.asset,
              amount: PkrAmount.fromRupees(1000000), // Rs 1,000,000
            ),
            JournalLineDraft.debit(
              accountId: accountB,
              accountType: AccountType.asset,
              amount: PkrAmount.fromRupees(200000), // Rs 200,000
            ),
            JournalLineDraft.credit(
              accountType: AccountType.equity,
              amount: PkrAmount.fromRupees(1200000),
            ),
          ],
        ),
        payload: {},
        action: (_) async {},
      );
    });

    tearDown(() async {
      await db.close();
    });

    test('posts valid internal transfer: atomic source decrease, destination increase, total owned funds invariant preserved (CT-050)', () async {
      // Total owned funds before = 1,000,000 + 200,000 = 1,200,000
      final balABefore = await projections.getAccountBalance(accountA);
      final balBBefore = await projections.getAccountBalance(accountB);
      expect(balABefore.currentBalance.paisa, equals(100000000));
      expect(balBBefore.currentBalance.paisa, equals(20000000));
      expect(
        balABefore.currentBalance.paisa + balBBefore.currentBalance.paisa,
        equals(120000000),
      );

      final draft = InternalTransferDraft(
        sourceAccountId: accountA,
        destinationAccountId: accountB,
        amount: PkrAmount.fromRupees(400000),
        transferDate: BusinessDate(2026, 10, 26),
        notes: 'Cash withdrawal from bank to safe',
      );

      final voucher = await paymentService.postInternalTransferVoucher(
        draft: draft,
      );

      // 1. Verify Voucher fields
      expect(voucher.id.value, isNotEmpty);
      expect(voucher.voucherType, equals(PaymentVoucherType.internalTransfer));
      expect(voucher.accountId, equals(accountA));
      expect(voucher.destinationAccountId, equals(accountB));
      expect(voucher.partyId, isNull);
      expect(voucher.dealId, isNull);
      expect(voucher.amount.paisa, equals(40000000));
      expect(voucher.notes, equals('Cash withdrawal from bank to safe'));

      // 2. Verify Account Balances
      final balAAfter = await projections.getAccountBalance(accountA);
      final balBAfter = await projections.getAccountBalance(accountB);
      expect(
        balAAfter.currentBalance.paisa,
        equals(60000000),
      ); // 1,000,000 - 400,000 = 600,000
      expect(
        balBAfter.currentBalance.paisa,
        equals(60000000),
      ); // 200,000 + 400,000 = 600,000

      // 3. Acceptance Criteria: Total owned funds invariant preserved
      expect(
        balAAfter.currentBalance.paisa + balBAfter.currentBalance.paisa,
        equals(120000000),
      );

      // 4. Acceptance Criteria: Zero party, revenue, or expense posting
      final journalEntries =
          await (db.select(db.journalEntries)..where(
                (e) => e.operationId.equals(
                  voucher.operationId.value.toLowerCase(),
                ),
              ))
              .get();
      expect(journalEntries, hasLength(1));

      final lines = await (db.select(
        db.journalLines,
      )..where((l) => l.entryId.equals(journalEntries.first.id))).get();
      expect(lines, hasLength(2));

      // Both lines must be Asset accounts, neither has a partyId
      for (final line in lines) {
        expect(line.accountType, equals(AccountType.asset.name));
        expect(line.partyId, isNull);
      }

      final debitLine = lines.firstWhere((l) => l.debitPaisa > 0);
      expect(debitLine.accountId, equals(accountB.value));
      expect(debitLine.debitPaisa, equals(40000000));

      final creditLine = lines.firstWhere((l) => l.creditPaisa > 0);
      expect(creditLine.accountId, equals(accountA.value));
      expect(creditLine.creditPaisa, equals(40000000));

      // 5. Verify Outbox sync event recorded atomically
      final outboxEvents =
          await (db.select(db.syncOutbox)..where(
                (o) => o.operationId.equals(
                  voucher.operationId.value.toLowerCase(),
                ),
              ))
              .get();
      expect(outboxEvents, hasLength(1));
      expect(outboxEvents.first.eventType, equals('INTERNAL_TRANSFER_POSTED'));
    });

    test('STRICT INSUFFICIENT FUNDS CHECK: blocks transfer when source balance < amount', () async {
      // Source Account A only has Rs 1,000,000
      // Requesting Rs 1,500,000
      final overTransfer = InternalTransferDraft(
        sourceAccountId: accountA,
        destinationAccountId: accountB,
        amount: PkrAmount.fromRupees(1500000),
        transferDate: BusinessDate(2026, 10, 26),
      );

      expect(
        () => paymentService.postInternalTransferVoucher(draft: overTransfer),
        throwsA(
          isA<InsufficientFundsFailure>().having(
            (e) => e.availableFunds.paisa,
            'availableFunds',
            equals(100000000),
          ),
        ),
      );

      // Verify no changes to balances
      expect(
        (await projections.getAccountBalance(accountA)).currentBalance.paisa,
        equals(100000000),
      );
      expect(
        (await projections.getAccountBalance(accountB)).currentBalance.paisa,
        equals(20000000),
      );

      // No vouchers inserted
      final vouchers =
          await (db.select(db.paymentVouchers)..where(
                (v) => v.voucherType.equals(
                  PaymentVoucherType.internalTransfer.dbValue,
                ),
              ))
              .get();
      expect(vouchers, isEmpty);
    });

    test(
      'rejects transfer when source and destination accounts are identical',
      () async {
        final sameAccountDraft = InternalTransferDraft(
          sourceAccountId: accountA,
          destinationAccountId: accountA, // SAME
          amount: PkrAmount.fromRupees(100000),
          transferDate: BusinessDate(2026, 10, 26),
        );

        expect(
          () => paymentService.postInternalTransferVoucher(
            draft: sameAccountDraft,
          ),
          throwsA(
            isA<ValidationFailure>().having(
              (e) => e.message,
              'message',
              contains('must be distinct'),
            ),
          ),
        );
      },
    );

    test('rejects non-positive transfer amounts', () async {
      final zeroDraft = InternalTransferDraft(
        sourceAccountId: accountA,
        destinationAccountId: accountB,
        amount: const PkrAmount.zero(),
        transferDate: BusinessDate(2026, 10, 26),
      );

      expect(
        () => paymentService.postInternalTransferVoucher(draft: zeroDraft),
        throwsA(
          isA<ValidationFailure>().having(
            (e) => e.message,
            'message',
            contains('greater than zero'),
          ),
        ),
      );
    });

    test('rejects transfer involving archived account', () async {
      // Archive destination account
      await (db.update(db.bankAccounts)
            ..where((a) => a.id.equals(accountB.value)))
          .write(BankAccountsCompanion(archivedAt: Value(DateTime.now())));

      final draft = InternalTransferDraft(
        sourceAccountId: accountA,
        destinationAccountId: accountB,
        amount: PkrAmount.fromRupees(100000),
        transferDate: BusinessDate(2026, 10, 26),
      );

      expect(
        () => paymentService.postInternalTransferVoucher(draft: draft),
        throwsA(
          isA<ValidationFailure>().having(
            (e) => e.message,
            'message',
            contains('archived destination account'),
          ),
        ),
      );
    });

    test('enforces idempotency: duplicate operationId is rejected', () async {
      final opId = uuidService.generateOperationId();

      final draft = InternalTransferDraft(
        sourceAccountId: accountA,
        destinationAccountId: accountB,
        amount: PkrAmount.fromRupees(100000),
        transferDate: BusinessDate(2026, 10, 26),
      );

      // First call succeeds
      await paymentService.postInternalTransferVoucher(
        draft: draft,
        operationId: opId,
      );

      // Duplicate call throws DuplicateOperationException
      expect(
        () => paymentService.postInternalTransferVoucher(
          draft: draft,
          operationId: opId,
        ),
        throwsA(isA<DuplicateOperationException>()),
      );
    });
  });
}
