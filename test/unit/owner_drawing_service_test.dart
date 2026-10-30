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
import 'package:afridicoaldealererp/features/payments/models/owner_drawing_draft.dart';
import 'package:afridicoaldealererp/features/payments/models/payment_voucher_type.dart';
import 'package:afridicoaldealererp/features/payments/services/payment_service.dart';

void main() {
  group('CT-053: Owner Drawings Unit Tests', () {
    late AppDatabase db;
    late UuidService uuidService;
    late UnitOfWork uow;
    late PaymentService paymentService;
    late ProjectionsService projections;

    final accountId = AccountId(
      '11111111-1111-4111-8111-111111111111',
    ); // Meezan Bank
    final partyId = PartyId('22222222-2222-4222-8222-222222222222');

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
              accountLabel: 'Meezan Bank Operations',
              bankName: const Value('Meezan Bank'),
              accountNumber: const Value('0101-01020304'),
              createdAt: now,
            ),
          );

      // Seed a party to ensure zero party ledger interference
      await db
          .into(db.parties)
          .insert(
            PartiesCompanion.insert(
              id: partyId.value,
              dealerId: 'dealer-1',
              name: 'Balochistan Mines Corp',
              normalizedName: 'balochistan mines corp',
              isSupplier: const Value(true),
              createdAt: now,
              updatedAt: now,
            ),
          );

      // Inject opening capital of Rs 1,000,000 into bank account
      await uow.executeCommand(
        operationId: uuidService.generateOperationId(),
        aggregateType: 'account',
        aggregateId: accountId.value,
        eventType: 'OPENING_BALANCE_ACCOUNT',
        accountingDate: BusinessDate(2026, 10, 25),
        journalEntry: JournalEntryDraft(
          memo: 'Capital injection',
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
        ),
        payload: {},
        action: (_) async {},
      );
    });

    tearDown(() async {
      await db.close();
    });

    test('posts valid owner drawing: reduces owned account, debits equity contra, never affects profit or parties (CT-053 / FN-11)', () async {
      // Available funds before: Rs 1,000,000
      final balBefore = await projections.getAccountBalance(accountId);
      expect(balBefore.currentBalance.paisa, equals(100000000));

      final partyBalBefore = await projections.getPartyBalance(partyId);
      expect(partyBalBefore.signedNetBalance.paisa, equals(0));

      final draft = OwnerDrawingDraft(
        accountId: accountId,
        amount: PkrAmount.fromRupees(350000),
        drawingDate: BusinessDate(2026, 10, 26),
        notes: 'Monthly personal household draw',
      );

      final voucher = await paymentService.postOwnerDrawingVoucher(
        draft: draft,
      );

      // 1. Verify Voucher fields
      expect(voucher.id.value, isNotEmpty);
      expect(voucher.voucherType, equals(PaymentVoucherType.ownerDrawing));
      expect(voucher.accountId, equals(accountId));
      expect(voucher.partyId, isNull);
      expect(voucher.dealId, isNull);
      expect(voucher.amount.paisa, equals(35000000));
      expect(voucher.notes, equals('Monthly personal household draw'));

      // 2. Acceptance Criteria: Owned account decreases once (from 1,000,000 to 650,000)
      final balAfter = await projections.getAccountBalance(accountId);
      expect(balAfter.currentBalance.paisa, equals(65000000));

      // 3. Acceptance Criteria: Owner equity contra increases (Debit Equity, Credit Asset)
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

      // Debit line: Equity (Owner Drawings contra)
      final debitLine = lines.firstWhere((l) => l.debitPaisa > 0);
      expect(debitLine.accountType, equals(AccountType.equity.name));
      expect(debitLine.debitPaisa, equals(35000000));
      expect(debitLine.partyId, isNull);

      // Credit line: Asset (Cash/Bank)
      final creditLine = lines.firstWhere((l) => l.creditPaisa > 0);
      expect(creditLine.accountId, equals(accountId.value));
      expect(creditLine.accountType, equals(AccountType.asset.name));
      expect(creditLine.creditPaisa, equals(35000000));
      expect(creditLine.partyId, isNull);

      // 4. Acceptance Criteria: NEVER an expense or profit reduction
      final expenseLines = await (db.select(
        db.journalLines,
      )..where((l) => l.accountType.equals(AccountType.expense.name))).get();
      expect(expenseLines, isEmpty);

      // 5. Acceptance Criteria: Party ledger completely unchanged
      final partyBalAfter = await projections.getPartyBalance(partyId);
      expect(partyBalAfter.signedNetBalance.paisa, equals(0));

      // 6. Outbox sync event recorded atomically
      final outboxEvents =
          await (db.select(db.syncOutbox)..where(
                (o) => o.operationId.equals(
                  voucher.operationId.value.toLowerCase(),
                ),
              ))
              .get();
      expect(outboxEvents, hasLength(1));
      expect(outboxEvents.first.eventType, equals('OWNER_DRAWING_POSTED'));
    });

    test('STRICT INSUFFICIENT FUNDS CHECK: blocks withdrawal when balance < amount', () async {
      // Account only has Rs 1,000,000. Requesting Rs 1,500,000.
      final overDraw = OwnerDrawingDraft(
        accountId: accountId,
        amount: PkrAmount.fromRupees(1500000),
        drawingDate: BusinessDate(2026, 10, 26),
      );

      expect(
        () => paymentService.postOwnerDrawingVoucher(draft: overDraw),
        throwsA(
          isA<InsufficientFundsFailure>().having(
            (e) => e.availableFunds.paisa,
            'availableFunds',
            equals(100000000),
          ),
        ),
      );

      // Balance unchanged
      expect(
        (await projections.getAccountBalance(accountId)).currentBalance.paisa,
        equals(100000000),
      );

      // Zero vouchers created
      final vouchers =
          await (db.select(db.paymentVouchers)..where(
                (v) => v.voucherType.equals(
                  PaymentVoucherType.ownerDrawing.dbValue,
                ),
              ))
              .get();
      expect(vouchers, isEmpty);
    });

    test('rejects non-positive withdrawal amounts', () async {
      final zeroDraft = OwnerDrawingDraft(
        accountId: accountId,
        amount: const PkrAmount.zero(),
        drawingDate: BusinessDate(2026, 10, 26),
      );

      expect(
        () => paymentService.postOwnerDrawingVoucher(draft: zeroDraft),
        throwsA(
          isA<ValidationFailure>().having(
            (e) => e.message,
            'message',
            contains('greater than zero'),
          ),
        ),
      );
    });

    test('rejects withdrawal from archived account', () async {
      await (db.update(db.bankAccounts)
            ..where((a) => a.id.equals(accountId.value)))
          .write(BankAccountsCompanion(archivedAt: Value(DateTime.now())));

      final draft = OwnerDrawingDraft(
        accountId: accountId,
        amount: PkrAmount.fromRupees(100000),
        drawingDate: BusinessDate(2026, 10, 26),
      );

      expect(
        () => paymentService.postOwnerDrawingVoucher(draft: draft),
        throwsA(
          isA<ValidationFailure>().having(
            (e) => e.message,
            'message',
            contains('archived account'),
          ),
        ),
      );
    });

    test('enforces idempotency: duplicate operationId is rejected', () async {
      final opId = uuidService.generateOperationId();

      final draft = OwnerDrawingDraft(
        accountId: accountId,
        amount: PkrAmount.fromRupees(100000),
        drawingDate: BusinessDate(2026, 10, 26),
      );

      await paymentService.postOwnerDrawingVoucher(
        draft: draft,
        operationId: opId,
      );

      expect(
        () => paymentService.postOwnerDrawingVoucher(
          draft: draft,
          operationId: opId,
        ),
        throwsA(isA<DuplicateOperationException>()),
      );
    });
  });
}
