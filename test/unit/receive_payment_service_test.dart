import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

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
import 'package:afridicoaldealererp/features/payments/models/payment_voucher_type.dart';
import 'package:afridicoaldealererp/features/payments/models/receive_payment_draft.dart';
import 'package:afridicoaldealererp/features/payments/services/payment_service.dart';

void main() {
  group('PaymentService Receive Payment Voucher Unit Tests (CT-044)', () {
    late AppDatabase db;
    late UuidService uuidService;
    late UnitOfWork uow;
    late PaymentService paymentService;
    late ProjectionsService projections;

    final accountId = AccountId('11111111-1111-4111-8111-111111111111');
    final partyId = PartyId('22222222-2222-4222-8222-222222222222');
    final dealId = DealId('33333333-3333-4333-8333-333333333333');

    setUp(() async {
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
      db = AppDatabase.forTesting(NativeDatabase.memory());
      uuidService = const UuidService();
      uow = UnitOfWork(db: db, uuidService: uuidService);
      paymentService = PaymentService(
        db: db,
        unitOfWork: uow,
        uuidService: uuidService,
      );
      projections = ProjectionsService(db);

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

      // Seed party (Customer)
      await db
          .into(db.parties)
          .insert(
            PartiesCompanion.insert(
              id: partyId.value,
              dealerId: 'dealer-1',
              name: 'Lucky Cement Industries',
              normalizedName: 'lucky cement industries',
              isCustomer: const Value(true),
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
    });

    tearDown(() async {
      await db.close();
    });

    test('posts valid receive payment voucher and balanced double-entry journal', () async {
      final draft = ReceivePaymentDraft(
        accountId: accountId,
        partyId: partyId,
        dealId: dealId,
        amount: PkrAmount.fromRupees(500000), // Rs 500,000
        paymentDate: BusinessDate(2026, 10, 27),
        notes: 'Online transfer via Meezan Bank Ref #992182',
      );

      final voucher = await paymentService.postReceivePaymentVoucher(
        draft: draft,
      );

      expect(voucher.id.value, isNotEmpty);
      expect(
        voucher.voucherType,
        equals(PaymentVoucherType.partyReceiptReceived),
      );
      expect(voucher.amount.paisa, equals(50000000));
      expect(voucher.dealId, equals(dealId));
      expect(voucher.notes, contains('Ref #992182'));

      // 1. Verify journal entry created and balanced
      final journalEntries = await db.select(db.journalEntries).get();
      expect(journalEntries, hasLength(1));
      final entry = journalEntries.first;
      expect(entry.operationId, equals(voucher.operationId.value));
      expect(entry.memo, startsWith('Payment received from '));

      // 2. Verify journal lines: Debit Account, Credit Party
      final lines = await (db.select(
        db.journalLines,
      )..where((l) => l.entryId.equals(entry.id))).get();
      expect(lines, hasLength(2));

      final debitLine = lines.firstWhere((l) => l.debitPaisa > 0);
      expect(debitLine.accountId, equals(accountId.value));
      expect(debitLine.debitPaisa, equals(50000000));
      expect(debitLine.creditPaisa, equals(0));

      final creditLine = lines.firstWhere((l) => l.creditPaisa > 0);
      expect(creditLine.partyId, equals(partyId.value));
      expect(creditLine.creditPaisa, equals(50000000));
      expect(creditLine.debitPaisa, equals(0));

      // 3. Verify Account projection increased by Rs 500,000
      final accountBal = await projections.getAccountBalance(accountId);
      expect(accountBal.currentBalance.paisa, equals(50000000));

      // 4. Verify Party signed balance decreased by Rs 500,000 (-500,000 paisa)
      final partyBal = await projections.getPartyBalance(partyId);
      expect(partyBal.signedNetBalance.paisa, equals(-50000000));

      // 5. Verify Outbox event recorded atomically
      final outboxEvents = await db.select(db.syncOutbox).get();
      expect(outboxEvents, hasLength(1));
      expect(outboxEvents.first.operationId, equals(voucher.operationId.value));
      expect(outboxEvents.first.aggregateType, equals('payment_voucher'));
    });

    test('missing deal reference (FN-04) updates party and account but leaves deal untouched', () async {
      final initialDeal = await (db.select(
        db.deals,
      )..where((d) => d.id.equals(dealId.value))).getSingle();
      expect(initialDeal.status, equals(DealStatus.completed.name));

      final unreferencedDraft = ReceivePaymentDraft(
        accountId: accountId,
        partyId: partyId,
        dealId: null, // OMITTED DEAL REFERENCE
        amount: PkrAmount.fromRupees(250000),
        paymentDate: BusinessDate(2026, 10, 27),
      );

      final voucher = await paymentService.postReceivePaymentVoucher(
        draft: unreferencedDraft,
      );

      expect(voucher.hasDealReference, isFalse);
      expect(voucher.dealId, isNull);

      // Verify deal status remains completely unchanged
      final dealAfter = await (db.select(
        db.deals,
      )..where((d) => d.id.equals(dealId.value))).getSingle();
      expect(dealAfter.status, equals(DealStatus.completed.name));

      // But party and account are updated
      final accountBal = await projections.getAccountBalance(accountId);
      expect(accountBal.currentBalance.paisa, equals(25000000));

      final partyBal = await projections.getPartyBalance(partyId);
      expect(partyBal.signedNetBalance.paisa, equals(-25000000));
    });

    test('supports advance/overpayment behavior without creating phantom sales (FN-08)', () async {
      // Customer has zero balance. Customer sends Rs 1,000,000 in advance.
      final advanceDraft = ReceivePaymentDraft(
        accountId: accountId,
        partyId: partyId,
        amount: PkrAmount.fromRupees(1000000),
        paymentDate: BusinessDate(2026, 10, 27),
        notes: 'Advance booking deposit',
      );

      final voucher = await paymentService.postReceivePaymentVoucher(
        draft: advanceDraft,
      );
      expect(voucher.amount.paisa, equals(100000000));

      // Party balance becomes negative (dealer owes coal/refund to customer)
      final partyBal = await projections.getPartyBalance(partyId);
      expect(partyBal.signedNetBalance.paisa, equals(-100000000));
      expect(partyBal.isPayable, isTrue);
    });

    test('rejects non-positive payment amounts', () async {
      final zeroDraft = ReceivePaymentDraft(
        accountId: accountId,
        partyId: partyId,
        amount: PkrAmount.zero(),
        paymentDate: BusinessDate(2026, 10, 27),
      );

      expect(
        () => paymentService.postReceivePaymentVoucher(draft: zeroDraft),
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

      final draft = ReceivePaymentDraft(
        accountId: accountId,
        partyId: partyId,
        amount: PkrAmount.fromRupees(100000),
        paymentDate: BusinessDate(2026, 10, 27),
      );

      expect(
        () => paymentService.postReceivePaymentVoucher(draft: draft),
        throwsA(
          isA<ValidationFailure>().having(
            (e) => e.message,
            'message',
            contains('archived account'),
          ),
        ),
      );
    });

    test('rejects payment referencing non-existent party or deal', () async {
      final fakePartyDraft = ReceivePaymentDraft(
        accountId: accountId,
        partyId: PartyId('99999999-9999-4999-8999-999999999999'),
        amount: PkrAmount.fromRupees(100000),
        paymentDate: BusinessDate(2026, 10, 27),
      );

      expect(
        () => paymentService.postReceivePaymentVoucher(draft: fakePartyDraft),
        throwsA(isA<InvalidReferenceFailure>()),
      );

      final fakeDealDraft = ReceivePaymentDraft(
        accountId: accountId,
        partyId: partyId,
        dealId: DealId('99999999-9999-4999-8999-999999999999'),
        amount: PkrAmount.fromRupees(100000),
        paymentDate: BusinessDate(2026, 10, 27),
      );

      expect(
        () => paymentService.postReceivePaymentVoucher(draft: fakeDealDraft),
        throwsA(isA<InvalidReferenceFailure>()),
      );
    });

    test('enforces idempotency: duplicate operationId is blocked', () async {
      final opId = uuidService.generateOperationId();

      final draft = ReceivePaymentDraft(
        accountId: accountId,
        partyId: partyId,
        amount: PkrAmount.fromRupees(150000),
        paymentDate: BusinessDate(2026, 10, 27),
      );

      // First execution succeeds
      await paymentService.postReceivePaymentVoucher(
        draft: draft,
        operationId: opId,
      );

      // Second execution with same operationId throws DuplicateOperationException
      expect(
        () => paymentService.postReceivePaymentVoucher(
          draft: draft,
          operationId: opId,
        ),
        throwsA(isA<DuplicateOperationException>()),
      );
    });
  });
}
