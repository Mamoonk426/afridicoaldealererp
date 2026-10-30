import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/core/accounting/journal_draft.dart';
import 'package:afridicoaldealererp/core/accounting/projections_models.dart';
import 'package:afridicoaldealererp/core/accounting/projections_service.dart';
import 'package:afridicoaldealererp/core/database/app_database.dart';
import 'package:afridicoaldealererp/core/database/unit_of_work.dart';
import 'package:afridicoaldealererp/core/identity/identifiers.dart';
import 'package:afridicoaldealererp/core/identity/uuid_service.dart';
import 'package:afridicoaldealererp/core/types/business_date.dart';
import 'package:afridicoaldealererp/core/types/pkr_amount.dart';

void main() {
  group('CT-043 Signed Unified Party Ledger Statement Unit Tests', () {
    late AppDatabase db;
    late UuidService uuidService;
    late UnitOfWork uow;
    late ProjectionsService projections;

    final partyId = PartyId('11111111-1111-4111-8111-111111111111');
    final accountId = AccountId('22222222-2222-4222-8222-222222222222');

    setUp(() async {
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
      db = AppDatabase.forTesting(NativeDatabase.memory());
      uuidService = const UuidService();
      uow = UnitOfWork(db: db, uuidService: uuidService);
      projections = ProjectionsService(db);

      final now = DateTime(2026, 10, 20);

      // Seed party
      await db
          .into(db.parties)
          .insert(
            PartiesCompanion.insert(
              id: partyId.value,
              dealerId: 'dealer-1',
              name: 'Unified Coal Partner',
              normalizedName: 'unified coal partner',
              isSupplier: const Value(true),
              isCustomer: const Value(true),
              createdAt: now,
              updatedAt: now,
            ),
          );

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
              createdAt: now,
            ),
          );
    });

    tearDown(() async {
      await db.close();
    });

    test(
      'initial ledger statement is empty with zero running balance',
      () async {
        final statement = await projections.getPartyLedgerStatement(partyId);

        expect(statement.partyId, equals(partyId));
        expect(statement.isEmpty, isTrue);
        expect(statement.entryCount, equals(0));
        expect(statement.totalDebits.paisa, equals(0));
        expect(statement.totalCredits.paisa, equals(0));
        expect(statement.closingSignedBalance.paisa, equals(0));
        expect(statement.isSettled, isTrue);
        expect(statement.isReceivable, isFalse);
        expect(statement.isPayable, isFalse);
      },
    );

    test('calculates deterministic running signed balance across purchase, payment, sale, receipt (FN-01)', () async {
      // 1. Confirmed Purchase: Credit Party Liability Rs. 1,000,000 (Effect: -Rs 1,000,000)
      await uow.executeCommand<void>(
        operationId: uuidService.generateOperationId(),
        aggregateType: 'PURCHASE',
        aggregateId: 'deal-1',
        eventType: 'PURCHASE_CONFIRMED',
        accountingDate: BusinessDate(2026, 10, 21),
        journalEntry: JournalEntryDraft(
          memo: 'Purchase coal D-DSK-000001',
          lines: [
            JournalLineDraft.debit(
              accountType: AccountType.asset,
              amount: PkrAmount.fromRupees(1000000),
            ),
            JournalLineDraft.credit(
              partyId: partyId,
              accountType: AccountType.liability,
              amount: PkrAmount.fromRupees(1000000),
              memo: 'Purchase obligation',
            ),
          ],
        ),
        payload: {},
        action: (ctx) async {},
      );

      var statement = await projections.getPartyLedgerStatement(partyId);
      expect(statement.entryCount, equals(1));
      expect(statement.entries[0].accountingDate, equals('2026-10-21'));
      expect(statement.entries[0].debit.paisa, equals(0));
      expect(statement.entries[0].credit.paisa, equals(100000000));
      expect(statement.entries[0].signedEffect.paisa, equals(-100000000));
      expect(
        statement.entries[0].runningSignedBalance.paisa,
        equals(-100000000),
      );
      expect(statement.closingSignedBalance.paisa, equals(-100000000));
      expect(statement.isPayable, isTrue);

      // 2. Partial Payment to Supplier: Debit Party Liability Rs. 400,000 (Effect: +Rs 400,000)
      await uow.executeCommand<void>(
        operationId: uuidService.generateOperationId(),
        aggregateType: 'PAYMENT',
        aggregateId: 'voucher-1',
        eventType: 'PAYMENT_MADE',
        accountingDate: BusinessDate(2026, 10, 22),
        journalEntry: JournalEntryDraft(
          memo: 'Partial payment made to supplier',
          lines: [
            JournalLineDraft.debit(
              partyId: partyId,
              accountType: AccountType.liability,
              amount: PkrAmount.fromRupees(400000),
              memo: 'Bank transfer',
            ),
            JournalLineDraft.credit(
              accountId: accountId,
              accountType: AccountType.asset,
              amount: PkrAmount.fromRupees(400000),
            ),
          ],
        ),
        payload: {},
        action: (ctx) async {},
      );

      statement = await projections.getPartyLedgerStatement(partyId);
      expect(statement.entryCount, equals(2));
      expect(statement.entries[1].accountingDate, equals('2026-10-22'));
      expect(statement.entries[1].debit.paisa, equals(40000000));
      expect(statement.entries[1].credit.paisa, equals(0));
      expect(statement.entries[1].signedEffect.paisa, equals(40000000));
      expect(
        statement.entries[1].runningSignedBalance.paisa,
        equals(-60000000),
      ); // -1M + 400K = -600K
      expect(statement.closingSignedBalance.paisa, equals(-60000000));
      expect(statement.isPayable, isTrue);

      // 3. Finalized Sale: Debit Customer Receivable Rs. 1,500,000 (Effect: +Rs 1,500,000)
      await uow.executeCommand<void>(
        operationId: uuidService.generateOperationId(),
        aggregateType: 'SALE',
        aggregateId: 'deal-1',
        eventType: 'SALE_FINALIZED',
        accountingDate: BusinessDate(2026, 10, 23),
        journalEntry: JournalEntryDraft(
          memo: 'Finalize sale D-DSK-000001',
          lines: [
            JournalLineDraft.debit(
              partyId: partyId,
              accountType: AccountType.asset,
              amount: PkrAmount.fromRupees(1500000),
              memo: 'Customer billable',
            ),
            JournalLineDraft.credit(
              accountType: AccountType.revenue,
              amount: PkrAmount.fromRupees(1500000),
            ),
          ],
        ),
        payload: {},
        action: (ctx) async {},
      );

      statement = await projections.getPartyLedgerStatement(partyId);
      expect(statement.entryCount, equals(3));
      expect(statement.entries[2].accountingDate, equals('2026-10-23'));
      expect(statement.entries[2].debit.paisa, equals(150000000));
      expect(statement.entries[2].credit.paisa, equals(0));
      expect(statement.entries[2].signedEffect.paisa, equals(150000000));
      expect(
        statement.entries[2].runningSignedBalance.paisa,
        equals(90000000),
      ); // -600K + 1.5M = +900K
      expect(statement.closingSignedBalance.paisa, equals(90000000));
      expect(statement.isReceivable, isTrue);

      // 4. Customer Receipt: Credit Customer Receivable Rs. 900,000 (Effect: -Rs 900,000)
      await uow.executeCommand<void>(
        operationId: uuidService.generateOperationId(),
        aggregateType: 'PAYMENT',
        aggregateId: 'voucher-2',
        eventType: 'PAYMENT_RECEIVED',
        accountingDate: BusinessDate(2026, 10, 24),
        journalEntry: JournalEntryDraft(
          memo: 'Customer full settlement receipt',
          lines: [
            JournalLineDraft.debit(
              accountId: accountId,
              accountType: AccountType.asset,
              amount: PkrAmount.fromRupees(900000),
            ),
            JournalLineDraft.credit(
              partyId: partyId,
              accountType: AccountType.asset,
              amount: PkrAmount.fromRupees(900000),
              memo: 'Direct deposit',
            ),
          ],
        ),
        payload: {},
        action: (ctx) async {},
      );

      statement = await projections.getPartyLedgerStatement(partyId);
      expect(statement.entryCount, equals(4));
      expect(statement.entries[3].accountingDate, equals('2026-10-24'));
      expect(statement.entries[3].debit.paisa, equals(0));
      expect(statement.entries[3].credit.paisa, equals(90000000));
      expect(statement.entries[3].signedEffect.paisa, equals(-90000000));
      expect(
        statement.entries[3].runningSignedBalance.paisa,
        equals(0),
      ); // +900K - 900K = 0
      expect(statement.closingSignedBalance.paisa, equals(0));
      expect(statement.isSettled, isTrue);

      // Summary totals check
      expect(
        statement.totalDebits.paisa,
        equals(190000000),
      ); // 400K + 1.5M = 1.9M
      expect(
        statement.totalCredits.paisa,
        equals(190000000),
      ); // 1M + 900K = 1.9M
    });

    test('watchPartyLedgerStatement emits updates reactively when new journal entries are posted', () async {
      final stream = projections.watchPartyLedgerStatement(partyId);
      final emitted = <PartyLedgerStatement>[];

      final sub = stream.listen((s) => emitted.add(s));
      await Future<void>.delayed(const Duration(milliseconds: 20));

      // Post purchase
      await uow.executeCommand<void>(
        operationId: uuidService.generateOperationId(),
        aggregateType: 'PURCHASE',
        aggregateId: 'deal-2',
        eventType: 'PURCHASE_CONFIRMED',
        journalEntry: JournalEntryDraft(
          memo: 'Purchase coal D-DSK-000002',
          lines: [
            JournalLineDraft.debit(
              accountType: AccountType.asset,
              amount: PkrAmount.fromRupees(500000),
            ),
            JournalLineDraft.credit(
              partyId: partyId,
              accountType: AccountType.liability,
              amount: PkrAmount.fromRupees(500000),
            ),
          ],
        ),
        payload: {},
        action: (ctx) async {},
      );

      await Future<void>.delayed(const Duration(milliseconds: 50));
      await sub.cancel();

      expect(emitted, isNotEmpty);
      expect(emitted.last.closingSignedBalance.paisa, equals(-50000000));
      expect(emitted.last.isPayable, isTrue);
    });
  });
}
