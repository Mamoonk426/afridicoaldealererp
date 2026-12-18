import 'dart:convert';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/core/accounting/financial_reversal_service.dart';
import 'package:afridicoaldealererp/core/accounting/period_management_service.dart';
import 'package:afridicoaldealererp/core/accounting/projections_service.dart';
import 'package:afridicoaldealererp/core/database/app_database.dart'
    hide Deal, PaymentVoucher;
import 'package:afridicoaldealererp/core/database/unit_of_work.dart';
import 'package:afridicoaldealererp/core/identity/device_enrollment_service.dart';
import 'package:afridicoaldealererp/core/identity/device_installation.dart';
import 'package:afridicoaldealererp/core/identity/identifiers.dart';
import 'package:afridicoaldealererp/core/identity/uuid_service.dart';
import 'package:afridicoaldealererp/core/sync/models/cloud_sync_event.dart';
import 'package:afridicoaldealererp/core/sync/services/cloud_pull_client.dart';
import 'package:afridicoaldealererp/core/sync/services/cloud_pull_service.dart';
import 'package:afridicoaldealererp/core/sync/services/correction_history_outbox.dart';
import 'package:afridicoaldealererp/core/sync/services/network_connectivity_service.dart';
import 'package:afridicoaldealererp/core/types/business_date.dart';
import 'package:afridicoaldealererp/core/types/pkr_amount.dart';
import 'package:afridicoaldealererp/core/types/weight_mt.dart';
import 'package:afridicoaldealererp/features/corrections/models/transaction_correction.dart';
import 'package:afridicoaldealererp/features/corrections/services/transaction_correction_service.dart';
import 'package:afridicoaldealererp/features/deals/services/deal_service.dart';
import 'package:afridicoaldealererp/features/deliveries/models/delivery_draft.dart';
import 'package:afridicoaldealererp/features/deliveries/services/delivery_service.dart';
import 'package:afridicoaldealererp/features/expenses/services/expense_service.dart';
import 'package:afridicoaldealererp/features/payments/models/receive_payment_draft.dart';
import 'package:afridicoaldealererp/features/payments/services/payment_service.dart';

class _MockCloudPullClient implements CloudPullClient {
  final List<CloudSyncEvent> cloudStream = [];

  @override
  Future<List<CloudSyncEvent>> pullEvents({
    required String dealerId,
    String? afterCursor,
    int limit = 100,
  }) async {
    var filtered = cloudStream.where((e) => e.dealerId == dealerId).toList();
    if (afterCursor != null && afterCursor.isNotEmpty) {
      final afterIdx = filtered.indexWhere((e) => e.cursor == afterCursor);
      if (afterIdx != -1) {
        filtered = filtered.sublist(afterIdx + 1);
      }
    }
    return filtered.take(limit).toList();
  }
}

class _CorrectionHarness {
  _CorrectionHarness({
    required this.db,
    required this.uuid,
    required this.uow,
    required this.deviceService,
    required this.dealService,
    required this.paymentService,
    required this.expenseService,
    required this.deliveryService,
    required this.projections,
    required this.correctionService,
    required this.reversalService,
  });

  final AppDatabase db;
  final UuidService uuid;
  final UnitOfWork uow;
  final DeviceEnrollmentService deviceService;
  final DealService dealService;
  final PaymentService paymentService;
  final ExpenseService expenseService;
  final DeliveryService deliveryService;
  final ProjectionsService projections;
  final TransactionCorrectionService correctionService;
  final FinancialReversalService reversalService;

  static const dealerId = 'dealer-1';
  static final accountId = AccountId('11111111-1111-4111-8111-111111111111');
  static final supplierId = PartyId('22222222-2222-4222-8222-222222222222');
  static final customerId = PartyId('33333333-3333-4333-8333-333333333333');
  static final dealId = DealId('55555555-5555-4555-8555-555555555555');

  static Future<_CorrectionHarness> create() async {
    FlutterSecureStorage.setMockInitialValues({});
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    const uuid = UuidService();
    final periodService = PeriodManagementService(db);
    final uow = UnitOfWork(
      db: db,
      uuidService: uuid,
      periodService: periodService,
    );
    final deviceService = DeviceEnrollmentService(
      database: db,
      uuidService: uuid,
      defaultPlatform: DevicePlatform.desktop,
    );
    final dealService = DealService(
      database: db,
      uuidService: uuid,
      dealerId: dealerId,
      deviceEnrollmentService: deviceService,
      unitOfWork: uow,
    );
    final paymentService = PaymentService(
      db: db,
      unitOfWork: uow,
      uuidService: uuid,
    );
    final expenseService = ExpenseService(
      db: db,
      unitOfWork: uow,
      uuidService: uuid,
    );
    final deliveryService = DeliveryService(
      db: db,
      unitOfWork: uow,
      uuidService: uuid,
    );
    final reversalService = FinancialReversalService(
      db: db,
      unitOfWork: uow,
      uuidService: uuid,
      periodService: periodService,
      today: () => const BusinessDate(2026, 11, 2),
    );
    final projections = ProjectionsService(db);
    final correctionService = TransactionCorrectionService(
      db,
      reversalService,
      dealService,
      paymentService,
      expenseService,
      deliveryService,
      uuid,
    );

    final now = DateTime(2026, 10, 25);
    await db
        .into(db.bankAccounts)
        .insert(
          BankAccountsCompanion.insert(
            id: accountId.value,
            dealerId: dealerId,
            accountType: 'BANK',
            accountLabel: 'Meezan Bank - Main Operations',
            bankName: const Value('Meezan Bank'),
            createdAt: now,
          ),
        );
    await db
        .into(db.parties)
        .insert(
          PartiesCompanion.insert(
            id: supplierId.value,
            dealerId: dealerId,
            name: 'Balochistan Mines Corp',
            normalizedName: 'balochistan mines corp',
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
            dealerId: dealerId,
            name: 'Attock Cement',
            normalizedName: 'attock cement',
            isCustomer: const Value(true),
            createdAt: now,
            updatedAt: now,
          ),
        );
    await db
        .into(db.deals)
        .insert(
          DealsCompanion.insert(
            id: dealId.value,
            dealerId: dealerId,
            dealNumber: 'D-DSK-000001',
            devicePrefix: 'DSK',
            localSequence: 1,
            status: 'draft',
            createdAt: now,
            updatedAt: now,
          ),
        );

    return _CorrectionHarness(
      db: db,
      uuid: uuid,
      uow: uow,
      deviceService: deviceService,
      dealService: dealService,
      paymentService: paymentService,
      expenseService: expenseService,
      deliveryService: deliveryService,
      projections: projections,
      correctionService: correctionService,
      reversalService: reversalService,
    );
  }

  Future<void> postPurchase({
    int weightMt = 20,
    int ratePaisaPerMt = 3000000,
    BusinessDate date = const BusinessDate(2026, 10, 10),
  }) async {
    await dealService.recordPurchase(
      dealId: dealId,
      supplierPartyId: supplierId,
      purchaseDate: date,
      purchasedWeight: WeightMt.fromMt(weightMt.toDouble()),
      ratePaisaPerMt: ratePaisaPerMt,
      mineName: 'Pit 1',
      isDraft: true,
    );
    await dealService.confirmPurchasePosting(dealId: dealId);
  }
}

Future<({int debits, int credits})> _journalTotals(AppDatabase db) async {
  final lines = await db.select(db.journalLines).get();
  final debits = lines.fold<int>(0, (sum, line) => sum + line.debitPaisa);
  final credits = lines.fold<int>(0, (sum, line) => sum + line.creditPaisa);
  return (debits: debits, credits: credits);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  group('Correction history sync hardening', () {
    test('authored correction writes deterministic idempotent outbox metadata and duplicate request reuses it', () async {
      final h = await _CorrectionHarness.create();
      addTearDown(h.db.close);

      final original = await h.paymentService.postReceivePaymentVoucher(
        draft: ReceivePaymentDraft(
          accountId: _CorrectionHarness.accountId,
          partyId: _CorrectionHarness.customerId,
          dealId: _CorrectionHarness.dealId,
          amount: PkrAmount.fromRupees(500),
          paymentDate: const BusinessDate(2026, 10, 27),
          notes: 'Original receipt',
        ),
      );

      final originalEntryCount =
          (await h.db.select(h.db.journalEntries).get()).length;
      const correctionId = 'corr_stable_hardening_001';
      final first = await h.correctionService.correctTransaction(
        originalOperationId: original.operationId.value,
        correctionId: correctionId,
        reason: 'Receipt amount was entered incorrectly',
        replacement: ReceivePaymentReplacement(
          ReceivePaymentDraft(
            accountId: _CorrectionHarness.accountId,
            partyId: _CorrectionHarness.customerId,
            dealId: _CorrectionHarness.dealId,
            amount: PkrAmount.fromRupees(300),
            paymentDate: const BusinessDate(2026, 10, 28),
            notes: 'Corrected receipt',
          ),
        ),
      );

      expect(first.correction.id, correctionId);
      expect(first.correction.dealerId, _CorrectionHarness.dealerId);

      final storedRow = await (h.db.select(
        h.db.transactionCorrections,
      )..where((row) => row.id.equals(correctionId))).getSingle();
      expect(storedRow.dealerId, _CorrectionHarness.dealerId);

      final outboxes =
          await (h.db.select(h.db.syncOutbox)..where(
                (row) =>
                    row.eventType.equals(CorrectionHistoryOutbox.eventType),
              ))
              .get();
      expect(outboxes, hasLength(1));
      final outbox = outboxes.single;
      final expectedOperationId = h.uuid
          .generateDeterministicOperationId(
            'transaction-correction:dealer-1:$correctionId',
          )
          .value
          .toLowerCase();
      expect(outbox.operationId, expectedOperationId);
      expect(outbox.aggregateType, CorrectionHistoryOutbox.aggregateType);
      expect(outbox.aggregateId, correctionId);
      expect(outbox.dealerId, _CorrectionHarness.dealerId);
      expect(outbox.status, 'pending');
      expect(outbox.createdAt, first.correction.createdAt);

      final payload = jsonDecode(outbox.payloadJson) as Map<String, dynamic>;
      expect(payload['correction_id'], correctionId);
      expect(payload['dealer_id'], _CorrectionHarness.dealerId);
      expect(payload['transaction_type'], 'customer_receipt');
      expect(payload['original_operation_id'], original.operationId.value);
      expect(
        payload['original_journal_entry_id'],
        first.correction.originalJournalEntryId,
      );
      expect(
        payload['reversal_journal_entry_id'],
        first.correction.reversalJournalEntryId,
      );
      expect(
        payload['reversal_operation_id'],
        first.correction.reversalOperationId,
      );
      expect(
        payload['replacement_operation_id'],
        first.correction.replacementOperationId,
      );
      expect(
        payload['replacement_journal_entry_id'],
        first.correction.replacementJournalEntryId,
      );
      expect(payload['previous_correction_id'], isNull);
      expect(payload['status'], 'completed');

      final inboxRow =
          await (h.db.select(h.db.inboxDedup)
                ..where((row) => row.operationId.equals(expectedOperationId)))
              .getSingleOrNull();
      expect(inboxRow, isNotNull);

      final entriesAfterFirst = await h.db.select(h.db.journalEntries).get();
      expect(
        entriesAfterFirst.length,
        originalEntryCount + 2,
        reason: 'Correction metadata must not create an extra journal entry.',
      );

      final duplicate = await h.correctionService.correctTransaction(
        originalOperationId: original.operationId.value,
        correctionId: correctionId,
        reason: 'A conflicting duplicate must not mutate stored history',
        replacement: ReceivePaymentReplacement(
          ReceivePaymentDraft(
            accountId: _CorrectionHarness.accountId,
            partyId: _CorrectionHarness.customerId,
            dealId: _CorrectionHarness.dealId,
            amount: PkrAmount.fromRupees(999),
            paymentDate: const BusinessDate(2026, 10, 29),
          ),
        ),
      );
      expect(duplicate.correction.id, correctionId);
      expect(duplicate.correction.reason, first.correction.reason);
      expect(
        (await h.db.select(h.db.journalEntries).get()).length,
        entriesAfterFirst.length,
      );
      expect(
        (await h.db.select(h.db.syncOutbox).get())
            .where((row) => row.eventType == CorrectionHistoryOutbox.eventType)
            .length,
        1,
      );

      await (h.db.delete(
        h.db.syncOutbox,
      )..where((row) => row.operationId.equals(expectedOperationId))).go();
      final retried = await h.correctionService.correctTransaction(
        originalOperationId: original.operationId.value,
        correctionId: correctionId,
        reason: 'Retry after outbox loss',
      );
      expect(retried.correction.id, correctionId);
      final recreated =
          await (h.db.select(h.db.syncOutbox)
                ..where((row) => row.operationId.equals(expectedOperationId)))
              .getSingleOrNull();
      expect(recreated, isNotNull);
      expect(recreated!.aggregateId, correctionId);
    });

    test(
      'legacy correction backfill populates dealer, outbox, and inbox once',
      () async {
        final h = await _CorrectionHarness.create();
        addTearDown(h.db.close);

        final now = DateTime(2026, 10, 30, 9);
        await h.db
            .into(h.db.transactionCorrections)
            .insert(
              TransactionCorrectionsCompanion.insert(
                id: 'corr_legacy_no_dealer',
                transactionType: 'general_expense',
                originalTransactionId: 'legacy-expense-id',
                reason: 'Legacy correction without sync metadata',
                postingDate: '2026-10-30',
                createdAt: now,
              ),
            );
        await h.db
            .into(h.db.transactionCorrections)
            .insert(
              TransactionCorrectionsCompanion.insert(
                id: 'corr_legacy_with_marker',
                transactionType: 'general_expense',
                originalTransactionId: 'legacy-expense-id-2',
                reason: 'Legacy correction already has an outbox marker',
                postingDate: '2026-10-29',
                createdAt: now.subtract(const Duration(days: 1)),
              ),
            );
        await h.db
            .into(h.db.syncOutbox)
            .insert(
              SyncOutboxCompanion.insert(
                id: h.uuid.generate(),
                operationId: h.uuid.generate(),
                aggregateType: CorrectionHistoryOutbox.aggregateType,
                aggregateId: 'corr_legacy_with_marker',
                eventType: CorrectionHistoryOutbox.eventType,
                payloadJson: '{}',
                createdAt: now.subtract(const Duration(days: 1)),
              ),
            );

        final outbox = CorrectionHistoryOutbox(db: h.db, uuidService: h.uuid);
        final queued = await outbox.enqueueMissingForDealer(
          _CorrectionHarness.dealerId,
        );
        expect(queued, 1);
        expect(
          await outbox.enqueueMissingForDealer(_CorrectionHarness.dealerId),
          0,
        );

        final legacy = await (h.db.select(
          h.db.transactionCorrections,
        )..where((row) => row.id.equals('corr_legacy_no_dealer'))).getSingle();
        expect(legacy.dealerId, _CorrectionHarness.dealerId);

        final marked =
            await (h.db.select(h.db.transactionCorrections)
                  ..where((row) => row.id.equals('corr_legacy_with_marker')))
                .getSingle();
        expect(marked.dealerId, _CorrectionHarness.dealerId);

        final legacyOutbox =
            await (h.db.select(h.db.syncOutbox)..where(
                  (row) => row.aggregateId.equals('corr_legacy_no_dealer'),
                ))
                .getSingle();
        expect(legacyOutbox.operationId, outbox.operationIdFor(legacy));
        expect(legacyOutbox.eventType, CorrectionHistoryOutbox.eventType);
        final payload =
            jsonDecode(legacyOutbox.payloadJson) as Map<String, dynamic>;
        expect(payload['dealer_id'], _CorrectionHarness.dealerId);
        expect(
          await (h.db.select(h.db.syncOutbox)..where(
                (row) => row.aggregateId.equals('corr_legacy_with_marker'),
              ))
              .get(),
          hasLength(1),
        );

        final legacyInbox =
            await (h.db.select(h.db.inboxDedup)..where(
                  (row) => row.operationId.equals(legacyOutbox.operationId),
                ))
                .getSingleOrNull();
        expect(legacyInbox, isNotNull);
      },
    );
  });

  group('Correction history replay hardening', () {
    test('out-of-order journal and chained correction events replay idempotently with resolved links', () async {
      const dealerId = 'dealer-quetta-01';
      const uuid = UuidService();
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final cloud = _MockCloudPullClient();
      final pull = CloudPullService(
        db: db,
        pullClient: cloud,
        projectionsService: ProjectionsService(db),
        connectivityService: ControllableNetworkConnectivityService(
          initialOnline: true,
        ),
      );

      final e0Id = uuid.generate();
      final e1Id = uuid.generate();
      final e2Id = uuid.generate();
      final e3Id = uuid.generate();
      final e4Id = uuid.generate();
      final opOrig = uuid.generateOperationId().value.toLowerCase();
      final opRev = uuid.generateOperationId().value.toLowerCase();
      final opRepl = uuid.generateOperationId().value.toLowerCase();
      final opRev2 = uuid.generateOperationId().value.toLowerCase();
      final opRepl2 = uuid.generateOperationId().value.toLowerCase();
      final c1Id = 'corr_remote_chain_1';
      final c2Id = 'corr_remote_chain_2';
      final c1Op = uuid
          .generateDeterministicOperationId(
            'transaction-correction:$dealerId:$c1Id',
          )
          .value
          .toLowerCase();
      final c2Op = uuid
          .generateDeterministicOperationId(
            'transaction-correction:$dealerId:$c2Id',
          )
          .value
          .toLowerCase();

      CloudJournalEntryDto journal(
        String id,
        String opId,
        String date, {
        String? reversalOf,
      }) {
        return CloudJournalEntryDto(
          id: id,
          operationId: opId,
          accountingDate: date,
          memo: 'Journal $opId',
          reversalOfEntryId: reversalOf,
          lines: [
            CloudJournalLineDto(
              id: '$id-line-1',
              accountType: 'expense',
              debitPaisa: 1000,
              creditPaisa: 0,
              memo: 'debit',
            ),
            CloudJournalLineDto(
              id: '$id-line-2',
              accountType: 'asset',
              debitPaisa: 0,
              creditPaisa: 1000,
              memo: 'credit',
            ),
          ],
        );
      }

      CloudSyncEvent journalEvent({
        required String id,
        required String opId,
        required String cursor,
        required CloudJournalEntryDto dto,
        required DateTime createdAt,
      }) {
        return CloudSyncEvent(
          id: id,
          operationId: opId,
          dealerId: dealerId,
          aggregateType: 'JOURNAL_ENTRY',
          aggregateId: dto.id,
          eventType: 'JOURNAL_ENTRY_POSTED',
          payload: const {},
          createdAt: createdAt,
          cursor: cursor,
          journalEntry: dto,
        );
      }

      Map<String, dynamic> correctionPayload({
        required String correctionId,
        required String originalOp,
        required String reversalOp,
        required String replacementOp,
        required String originalEntityId,
        required String replacementEntityId,
        String? previousCorrectionId,
      }) {
        return {
          'correction_id': correctionId,
          'dealer_id': dealerId,
          'transaction_type': 'customer_receipt',
          'original_transaction_id': originalEntityId,
          'original_operation_id': originalOp,
          'reversal_operation_id': reversalOp,
          'replacement_transaction_id': replacementEntityId,
          'replacement_operation_id': replacementOp,
          'reason': 'Remote correction $correctionId',
          'posting_date': '2026-10-31',
          'status': 'completed',
          'previous_correction_id': previousCorrectionId,
          'created_at': '2026-10-31T10:00:00.000Z',
        };
      }

      CloudSyncEvent correctionEvent({
        required String eventId,
        required String opId,
        required String correctionId,
        required String cursor,
        required Map<String, dynamic> payload,
        required DateTime createdAt,
      }) {
        return CloudSyncEvent(
          id: eventId,
          operationId: opId,
          dealerId: dealerId,
          aggregateType: CorrectionHistoryOutbox.aggregateType,
          aggregateId: correctionId,
          eventType: CorrectionHistoryOutbox.eventType,
          payload: payload,
          createdAt: createdAt,
          cursor: cursor,
        );
      }

      final dtoE0 = journal(e0Id, opOrig, '2026-10-27');
      final dtoE1 = journal(e1Id, opRev, '2026-10-28', reversalOf: e0Id);
      final dtoE2 = journal(e2Id, opRepl, '2026-10-28');
      final dtoE3 = journal(e3Id, opRev2, '2026-10-30', reversalOf: e2Id);
      final dtoE4 = journal(e4Id, opRepl2, '2026-10-30');

      final c1Payload = correctionPayload(
        correctionId: c1Id,
        originalOp: opOrig,
        reversalOp: opRev,
        replacementOp: opRepl,
        originalEntityId: 'voucher-1',
        replacementEntityId: 'voucher-2',
      );
      final c2Payload = correctionPayload(
        correctionId: c2Id,
        originalOp: opRepl,
        reversalOp: opRev2,
        replacementOp: opRepl2,
        originalEntityId: 'voucher-2',
        replacementEntityId: 'voucher-3',
        previousCorrectionId: c1Id,
      );

      // Deliberately out of causal order: chained correction, child correction,
      // reversal before its target journal, and replacement reversal before its
      // target journal.
      cloud.cloudStream.addAll([
        correctionEvent(
          eventId: 'evt-c2',
          opId: c2Op,
          correctionId: c2Id,
          cursor: 'cursor-1',
          payload: c2Payload,
          createdAt: DateTime(2026, 10, 31, 10, 2),
        ),
        correctionEvent(
          eventId: 'evt-c1',
          opId: c1Op,
          correctionId: c1Id,
          cursor: 'cursor-2',
          payload: c1Payload,
          createdAt: DateTime(2026, 10, 31, 10, 1),
        ),
        journalEvent(
          id: 'evt-e1',
          opId: opRev,
          cursor: 'cursor-3',
          dto: dtoE1,
          createdAt: DateTime(2026, 10, 28),
        ),
        journalEvent(
          id: 'evt-e3',
          opId: opRev2,
          cursor: 'cursor-4',
          dto: dtoE3,
          createdAt: DateTime(2026, 10, 30, 10, 2),
        ),
        journalEvent(
          id: 'evt-e4',
          opId: opRepl2,
          cursor: 'cursor-5',
          dto: dtoE4,
          createdAt: DateTime(2026, 10, 30, 10, 3),
        ),
        journalEvent(
          id: 'evt-e0',
          opId: opOrig,
          cursor: 'cursor-6',
          dto: dtoE0,
          createdAt: DateTime(2026, 10, 27),
        ),
        journalEvent(
          id: 'evt-e2',
          opId: opRepl,
          cursor: 'cursor-7',
          dto: dtoE2,
          createdAt: DateTime(2026, 10, 28, 10, 1),
        ),
      ]);

      final result = await pull.pullAndReplay(dealerId: dealerId);
      expect(result.isSuccess, isTrue, reason: result.errorMessage);
      expect(result.eventsRequeued, greaterThanOrEqualTo(2));

      final corrections = await db.select(db.transactionCorrections).get();
      expect(corrections, hasLength(2));
      final c1 = corrections.singleWhere((row) => row.id == c1Id);
      final c2 = corrections.singleWhere((row) => row.id == c2Id);
      expect(c1.dealerId, dealerId);
      expect(c1.originalJournalEntryId, e0Id);
      expect(c1.reversalJournalEntryId, e1Id);
      expect(c1.replacementJournalEntryId, e2Id);
      expect(c1.previousCorrectionId, isNull);
      expect(c2.originalJournalEntryId, e2Id);
      expect(c2.reversalJournalEntryId, e3Id);
      expect(c2.replacementJournalEntryId, e4Id);
      expect(c2.previousCorrectionId, c1Id);

      expect(await db.select(db.syncDependencyQueue).get(), isEmpty);

      final outbox = await db.select(db.syncOutbox).get();
      final correctionOutbox = outbox
          .where((row) => row.eventType == CorrectionHistoryOutbox.eventType)
          .toList();
      expect(correctionOutbox, hasLength(2));
      for (final row in correctionOutbox) {
        expect(row.status, 'synced');
        expect(row.remoteCommitId, row.operationId);
        expect(row.syncedAt, isNotNull);
      }
      expect(correctionOutbox.map((row) => row.operationId).toSet(), {
        c1Op,
        c2Op,
      });

      final dedup = await db.select(db.inboxDedup).get();
      final dedupOps = dedup.map((row) => row.operationId).toSet();
      expect(
        dedupOps,
        containsAll({c1Op, c2Op, opOrig, opRev, opRepl, opRev2, opRepl2}),
      );

      // Duplicate delivery of an already-applied correction event with a new
      // cursor must remain idempotent and must not duplicate history rows.
      await db.transaction(() async {
        await (db.delete(
          db.inboxDedup,
        )..where((row) => row.operationId.equals(c1Op))).go();
      });
      cloud.cloudStream.add(
        correctionEvent(
          eventId: 'evt-c1-duplicate',
          opId: c1Op,
          correctionId: c1Id,
          cursor: 'cursor-8',
          payload: c1Payload,
          createdAt: DateTime(2026, 10, 31, 10, 1),
        ),
      );
      final replay = await pull.pullAndReplay(dealerId: dealerId);
      expect(replay.isSuccess, isTrue, reason: replay.errorMessage);
      expect(await db.select(db.transactionCorrections).get(), hasLength(2));
      expect(
        (await db.select(db.syncOutbox).get())
            .where((row) => row.eventType == CorrectionHistoryOutbox.eventType)
            .length,
        2,
      );
      expect(
        (await (db.select(
          db.inboxDedup,
        )..where((row) => row.operationId.equals(c1Op))).getSingleOrNull()),
        isNotNull,
      );
    });

    test('out-of-order correction replay retains unresolved references until dependencies arrive', () async {
      const dealerId = 'dealer-quetta-02';
      const uuid = UuidService();
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final cloud = _MockCloudPullClient();
      final pull = CloudPullService(
        db: db,
        pullClient: cloud,
        projectionsService: ProjectionsService(db),
        connectivityService: ControllableNetworkConnectivityService(
          initialOnline: true,
        ),
      );

      final opOrig = uuid.generateOperationId().value.toLowerCase();
      final opRev = uuid.generateOperationId().value.toLowerCase();
      final correctionId = 'corr_unresolved_1';
      final correctionOp = uuid
          .generateDeterministicOperationId(
            'transaction-correction:$dealerId:$correctionId',
          )
          .value
          .toLowerCase();

      cloud.cloudStream.add(
        CloudSyncEvent(
          id: 'evt-unresolved-correction',
          operationId: correctionOp,
          dealerId: dealerId,
          aggregateType: CorrectionHistoryOutbox.aggregateType,
          aggregateId: correctionId,
          eventType: CorrectionHistoryOutbox.eventType,
          payload: {
            'correction_id': correctionId,
            'dealer_id': dealerId,
            'transaction_type': 'general_expense',
            'original_transaction_id': 'expense-1',
            'original_operation_id': opOrig,
            'reversal_operation_id': opRev,
            'reason': 'Awaiting original and reversal journals',
            'posting_date': '2026-10-31',
            'status': 'completed',
          },
          createdAt: DateTime(2026, 10, 31, 12),
          cursor: 'cursor-1',
        ),
      );

      final first = await pull.pullAndReplay(dealerId: dealerId);
      expect(first.isSuccess, isFalse);
      expect(first.eventsRequeued, 1);
      expect(await db.select(db.transactionCorrections).get(), isEmpty);
      expect(await db.select(db.syncDependencyQueue).get(), hasLength(1));
      expect(
        (await db.select(db.syncOutbox).get()).where(
          (row) => row.eventType == CorrectionHistoryOutbox.eventType,
        ),
        isEmpty,
      );

      // Retrying the pull while dependencies are still absent must keep the
      // unresolved event queued without duplicating it.
      final second = await pull.pullAndReplay(dealerId: dealerId);
      expect(second.isSuccess, isFalse);
      expect(await db.select(db.syncDependencyQueue).get(), hasLength(1));
      expect(await db.select(db.transactionCorrections).get(), isEmpty);
    });
  });

  group('Purchase correction hardening', () {
    test('purchase replacement allocates a new deal number and converges inventory and supplier payable', () async {
      final h = await _CorrectionHarness.create();
      addTearDown(h.db.close);
      await h.postPurchase();

      final originalEntry = (await h.db.select(h.db.journalEntries).get())
          .singleWhere((entry) => entry.reversalOfEntryId == null);
      final originalOp = originalEntry.operationId;

      final result = await h.correctionService.correctTransaction(
        originalOperationId: originalOp,
        reason: 'Purchase rate and weight were entered incorrectly',
        replacement: PurchaseReplacement(
          supplierPartyId: _CorrectionHarness.supplierId,
          purchaseDate: const BusinessDate(2026, 10, 20),
          purchasedWeight: WeightMt.fromMt(25),
          ratePaisaPerMt: 3200000,
          mineName: 'Pit 9',
        ),
      );

      final correction = result.correction;
      expect(correction.transactionType, 'purchase');
      expect(correction.replacementDealId, isNotNull);
      expect(correction.previousCorrectionId, isNull);
      expect(correction.dealerId, _CorrectionHarness.dealerId);
      final summary = jsonDecode(
        correction.replacementSummaryJson!,
      ) as Map<String, dynamic>;
      expect(summary['deal_number'], 'D-DSK-000002');
      expect(summary['purchased_weight_kg'], 25000);

      final deals = await h.db.select(h.db.deals).get();
      expect(deals, hasLength(2));
      final oldDeal = deals.singleWhere(
        (row) => row.id == _CorrectionHarness.dealId.value,
      );
      final newDeal = deals.singleWhere(
        (row) => row.id == correction.replacementDealId,
      );
      expect(oldDeal.status, 'reversed');
      expect(oldDeal.isReversed, isTrue);
      expect(newDeal.dealNumber, 'D-DSK-000002');
      expect(newDeal.localSequence, 2);
      expect(newDeal.status, 'pending_sale');

      final purchases = await h.db.select(h.db.purchases).get();
      expect(purchases, hasLength(2));
      final oldPurchase = purchases.singleWhere(
        (row) => row.dealId == oldDeal.id,
      );
      final newPurchase = purchases.singleWhere(
        (row) => row.dealId == newDeal.id,
      );
      expect(oldPurchase.status, 'reversed');
      expect(newPurchase.status, 'posted');
      expect(newPurchase.purchasedWeightKg, 25000);
      expect(newPurchase.totalAmountPaisa, 80000000);

      final lots = await h.db.select(h.db.virtualInventoryLots).get();
      expect(lots, hasLength(2));
      expect(
        lots.singleWhere((row) => row.dealId == oldDeal.id).isReleased,
        isTrue,
      );
      final activeLot = lots.singleWhere((row) => row.dealId == newDeal.id);
      expect(activeLot.isReleased, isFalse);
      expect(activeLot.weightKg, 25000);
      expect(activeLot.costBasisPaisa, 80000000);

      final inventory = await h.projections.getVirtualInventoryPosition();
      expect(inventory.activeLotsCount, 1);
      expect(inventory.totalWeight.inKg, 25000);
      expect(inventory.totalCostBasis.paisa, 80000000);

      final supplierBalance = await h.projections.getPartyBalance(
        _CorrectionHarness.supplierId,
      );
      expect(supplierBalance.signedNetBalance.paisa, -80000000);

      final totals = await _journalTotals(h.db);
      expect(totals.debits, totals.credits);
      expect(totals.debits, 200000000);

      final outbox =
          await (h.db.select(h.db.syncOutbox)..where(
                (row) =>
                    row.eventType.equals(CorrectionHistoryOutbox.eventType),
              ))
              .getSingle();
      final payload = jsonDecode(outbox.payloadJson) as Map<String, dynamic>;
      expect(payload['replacement_deal_id'], newDeal.id);
      expect(
        payload['replacement_operation_id'],
        correction.replacementOperationId,
      );
      expect(payload['reversal_operation_id'], correction.reversalOperationId);

      // A failed replacement must roll back the reversal, new deal, history
      // row, outbox row, and device sequence allocation atomically.
      final nextNumberBefore = await h.deviceService.peekNextDealNumber();
      final entriesBefore =
          (await h.db.select(h.db.journalEntries).get()).length;
      final outboxBefore = (await h.db.select(h.db.syncOutbox).get()).length;

      await expectLater(
        h.correctionService.correctTransaction(
          originalOperationId: correction.replacementOperationId!,
          reason: 'Retry with an invalid supplier must roll back fully',
          replacement: PurchaseReplacement(
            supplierPartyId: PartyId('99999999-9999-4999-8999-999999999999'),
            purchaseDate: const BusinessDate(2026, 10, 21),
            purchasedWeight: WeightMt.fromMt(30),
            ratePaisaPerMt: 3300000,
          ),
        ),
        throwsA(anything),
      );

      expect(
        await h.db.select(h.db.transactionCorrections).get(),
        hasLength(1),
      );
      expect(await h.db.select(h.db.deals).get(), hasLength(2));
      expect(
        (await h.db.select(h.db.journalEntries).get()).length,
        entriesBefore,
      );
      expect((await h.db.select(h.db.syncOutbox).get()).length, outboxBefore);
      expect(
        (await h.deviceService.peekNextDealNumber()).formatted,
        nextNumberBefore.formatted,
      );
      expect(
        (await h.db.select(h.db.purchases).get())
            .singleWhere((row) => row.dealId == newDeal.id)
            .status,
        'posted',
      );
      final inventoryAfterFailure = await h.projections
          .getVirtualInventoryPosition();
      expect(inventoryAfterFailure.activeLotsCount, 1);
      expect(inventoryAfterFailure.totalWeight.inKg, 25000);

      // Sequential correction of the replacement succeeds and links to the
      // previous correction.
      final second = await h.correctionService.correctTransaction(
        originalOperationId: correction.replacementOperationId!,
        reason: 'Correct the replacement purchase a second time',
        replacement: PurchaseReplacement(
          supplierPartyId: _CorrectionHarness.supplierId,
          purchaseDate: const BusinessDate(2026, 10, 22),
          purchasedWeight: WeightMt.fromMt(30),
          ratePaisaPerMt: 4000000,
          mineName: 'Pit 11',
        ),
      );
      expect(second.correction.previousCorrectionId, correction.id);
      final secondSummary = jsonDecode(
        second.correction.replacementSummaryJson!,
      ) as Map<String, dynamic>;
      expect(secondSummary['deal_number'], 'D-DSK-000003');
      expect(
        await h.db.select(h.db.transactionCorrections).get(),
        hasLength(2),
      );
      final dealsAfterSecond = await h.db.select(h.db.deals).get();
      expect(dealsAfterSecond, hasLength(3));
      final activeLotAfterSecond =
          (await h.db.select(h.db.virtualInventoryLots).get()).singleWhere(
            (row) => !row.isReleased,
          );
      expect(activeLotAfterSecond.dealId, second.correction.replacementDealId);
      expect(activeLotAfterSecond.weightKg, 30000);
      expect(activeLotAfterSecond.costBasisPaisa, 120000000);
      final supplierAfterSecond = await h.projections.getPartyBalance(
        _CorrectionHarness.supplierId,
      );
      expect(supplierAfterSecond.signedNetBalance.paisa, -120000000);
      final totalsAfterSecond = await _journalTotals(h.db);
      expect(totalsAfterSecond.debits, totalsAfterSecond.credits);
    });
  });

  group('Shortage correction hardening', () {
    test('shortage corrections reset delivery state, avoid duplicate inventory adjustments, and reconcile sale accounting', () async {
      final h = await _CorrectionHarness.create();
      addTearDown(h.db.close);
      await h.postPurchase(weightMt: 20, ratePaisaPerMt: 3000000);

      final delivery = await h.deliveryService.confirmDelivery(
        draft: DeliveryDraft(
          dealId: _CorrectionHarness.dealId,
          deliveredWeight: WeightMt.fromMt(18),
          deliveryDate: const BusinessDate(2026, 10, 12),
          receiverName: 'Gate Officer',
          destinationLocation: 'Plant',
          receivingSlipNumber: 'RCV-1',
        ),
      );
      expect(delivery.shortage.inKg, 2000);
      await h.deliveryService.approveShortage(
        deliveryId: delivery.id,
        reviewDate: const BusinessDate(2026, 10, 13),
        notes: 'Original shortage review',
      );

      var deliveryRow = await (h.db.select(
        h.db.deliveries,
      )..where((row) => row.id.equals(delivery.id.value))).getSingle();
      expect(deliveryRow.status, 'shortage_approved');
      var inventoryAsset = await h.projections.getVirtualInventoryPosition();
      expect(inventoryAsset.activeLotsCount, 1);
      expect(inventoryAsset.totalWeight.inKg, 20000);
      expect(inventoryAsset.totalCostBasis.paisa, 60000000);
      expect(
        (await h.projections.getPartyBalance(_CorrectionHarness.supplierId))
            .signedNetBalance
            .paisa,
        -60000000,
      );

      final firstShortageEntry = (await h.db.select(h.db.journalEntries).get())
          .singleWhere(
            (entry) =>
                (entry.memo ?? '').startsWith('Shortage recognition voucher:'),
          );
      final firstCorrection = await h.correctionService.correctTransaction(
        originalOperationId: firstShortageEntry.operationId,
        reason: 'Original shortage review date was incorrect',
        replacement: ShortageReplacement(
          reviewDate: const BusinessDate(2026, 10, 14),
          notes: 'First corrected shortage review',
        ),
      );
      expect(firstCorrection.correction.transactionType, 'shortage');
      expect(firstCorrection.correction.previousCorrectionId, isNull);
      expect(
        firstCorrection.correction.replacementTransactionId,
        delivery.id.value,
      );

      deliveryRow = await (h.db.select(
        h.db.deliveries,
      )..where((row) => row.id.equals(delivery.id.value))).getSingle();
      expect(deliveryRow.status, 'shortage_approved');
      expect(deliveryRow.deliveredWeightKg, 18000);
      expect(deliveryRow.shortageKg, 2000);
      expect(await h.db.select(h.db.virtualInventoryLots).get(), hasLength(1));
      expect(
        (await h.db.select(h.db.virtualInventoryLots).get()).single.isReleased,
        isFalse,
      );

      final secondCorrection = await h.correctionService.correctTransaction(
        originalOperationId: firstCorrection.correction.replacementOperationId!,
        reason: 'Second shortage review correction',
        replacement: ShortageReplacement(
          reviewDate: const BusinessDate(2026, 10, 15),
          notes: 'Second corrected shortage review',
        ),
      );
      expect(
        secondCorrection.correction.previousCorrectionId,
        firstCorrection.correction.id,
      );

      deliveryRow = await (h.db.select(
        h.db.deliveries,
      )..where((row) => row.id.equals(delivery.id.value))).getSingle();
      expect(deliveryRow.status, 'shortage_approved');
      expect(deliveryRow.deliveredWeightKg, 18000);
      expect(deliveryRow.shortageKg, 2000);
      expect(await h.db.select(h.db.virtualInventoryLots).get(), hasLength(1));

      final journals = await h.db.select(h.db.journalEntries).get();
      expect(journals, hasLength(6));
      final totals = await _journalTotals(h.db);
      expect(totals.debits, totals.credits);
      expect((await h.db.select(h.db.transactionCorrections).get()).length, 2);
      expect(
        (await h.db.select(h.db.syncOutbox).get())
            .where((row) => row.eventType == CorrectionHistoryOutbox.eventType)
            .length,
        2,
      );

      final activeShortageEntries = journals
          .where(
            (entry) =>
                entry.reversalOfEntryId == null &&
                (entry.memo ?? '').startsWith('Shortage recognition voucher:'),
          )
          .toList();
      expect(activeShortageEntries, hasLength(3));
      final activeLedgerLines = await h.db.select(h.db.journalLines).get();
      final shortageLossDebits = activeLedgerLines
          .where(
            (line) =>
                line.accountType == 'expense' &&
                line.debitPaisa > 0 &&
                (line.memo ?? '').toLowerCase().contains('shortage'),
          )
          .fold<int>(0, (sum, line) => sum + line.debitPaisa);
      // Original + two replacements posted, two reversals credited back.
      final shortageReversalCredits = activeLedgerLines
          .where(
            (line) =>
                line.accountType == 'expense' &&
                line.creditPaisa > 0 &&
                (line.memo ?? '').toLowerCase().contains('shortage'),
          )
          .fold<int>(0, (sum, line) => sum + line.creditPaisa);
      expect(shortageLossDebits, 18000000);
      expect(shortageReversalCredits, 12000000);

      final sale = await h.dealService.finalizeSalePosting(
        dealId: _CorrectionHarness.dealId,
        customerPartyId: _CorrectionHarness.customerId,
        saleDate: const BusinessDate(2026, 10, 16),
        soldWeight: WeightMt.fromMt(18),
        ratePaisaPerMt: 4000000,
      );
      expect(sale.sale, isNotNull);

      final releasedLots = await h.db.select(h.db.virtualInventoryLots).get();
      expect(releasedLots, hasLength(1));
      expect(releasedLots.single.isReleased, isTrue);
      expect(releasedLots.single.cogsAmountPaisa, 54000000);
      final inventoryAfterSale = await h.projections
          .getVirtualInventoryPosition();
      expect(inventoryAfterSale.activeLotsCount, 0);
      expect(inventoryAfterSale.totalWeight.inKg, 0);
      expect(inventoryAfterSale.totalCostBasis.paisa, 0);

      final customerBalance = await h.projections.getPartyBalance(
        _CorrectionHarness.customerId,
      );
      expect(customerBalance.signedNetBalance.paisa, 72000000);
      final supplierBalance = await h.projections.getPartyBalance(
        _CorrectionHarness.supplierId,
      );
      expect(supplierBalance.signedNetBalance.paisa, -60000000);

      final pnl = await h.projections.getBusinessProfitAndLoss(
        fromDate: const BusinessDate(2026, 10, 1),
        toDate: const BusinessDate(2026, 10, 31),
      );
      expect(pnl.totalRevenue.paisa, 72000000);
      expect(pnl.soldCoalCost.paisa, 60000000);
      expect(pnl.shortageCogsAdjustment.paisa, 6000000);
      expect(pnl.totalCogs.paisa, 54000000);
      expect(pnl.grossProfit.paisa, 18000000);
      expect(pnl.recognizedShortageLoss.paisa, 6000000);
      expect(pnl.netOperatingProfit.paisa, 12000000);

      final finalTotals = await _journalTotals(h.db);
      expect(finalTotals.debits, finalTotals.credits);
    });
  });

  group('Accounting reconciliation hardening', () {
    test('sale correction preserves balanced journals and reconciles bank, receivables, inventory, and profit', () async {
      final h = await _CorrectionHarness.create();
      addTearDown(h.db.close);
      await h.postPurchase(weightMt: 20, ratePaisaPerMt: 3000000);
      await h.dealService.finalizeSalePosting(
        dealId: _CorrectionHarness.dealId,
        customerPartyId: _CorrectionHarness.customerId,
        saleDate: const BusinessDate(2026, 10, 27),
        soldWeight: WeightMt.fromMt(20),
        ratePaisaPerMt: 4000000,
      );

      var customerBalance = await h.projections.getPartyBalance(
        _CorrectionHarness.customerId,
      );
      var supplierBalance = await h.projections.getPartyBalance(
        _CorrectionHarness.supplierId,
      );
      var pnl = await h.projections.getBusinessProfitAndLoss(
        fromDate: const BusinessDate(2026, 10, 1),
        toDate: const BusinessDate(2026, 10, 31),
      );
      var totals = await _journalTotals(h.db);
      expect(customerBalance.signedNetBalance.paisa, 80000000);
      expect(supplierBalance.signedNetBalance.paisa, -60000000);
      expect(pnl.totalRevenue.paisa, 80000000);
      expect(pnl.totalCogs.paisa, 60000000);
      expect(pnl.grossProfit.paisa, 20000000);
      expect(pnl.netOperatingProfit.paisa, 20000000);
      expect(totals.debits, totals.credits);
      expect(totals.debits, 200000000);

      final saleEntry = (await h.db.select(h.db.journalEntries).get())
          .singleWhere(
            (entry) => (entry.memo ?? '').startsWith('Sale finalization:'),
          );
      final correction = await h.correctionService.correctTransaction(
        originalOperationId: saleEntry.operationId,
        reason: 'Sold weight was overstated by two tonnes',
        replacement: SaleReplacement(
          customerPartyId: _CorrectionHarness.customerId,
          saleDate: const BusinessDate(2026, 10, 28),
          soldWeight: WeightMt.fromMt(18),
          ratePaisaPerMt: 4000000,
        ),
      );
      expect(correction.correction.transactionType, 'sale');

      customerBalance = await h.projections.getPartyBalance(
        _CorrectionHarness.customerId,
      );
      supplierBalance = await h.projections.getPartyBalance(
        _CorrectionHarness.supplierId,
      );
      expect(customerBalance.signedNetBalance.paisa, 72000000);
      expect(supplierBalance.signedNetBalance.paisa, -60000000);

      final deliveries = await h.db.select(h.db.deliveries).get();
      expect(deliveries, hasLength(2));
      final latestDelivery = deliveries.reduce(
        (a, b) => a.confirmedAt.isAfter(b.confirmedAt) ? a : b,
      );
      expect(latestDelivery.deliveredWeightKg, 18000);
      expect(latestDelivery.shortageKg, 2000);
      expect(latestDelivery.status, 'shortage_approved');

      final inventory = await h.projections.getVirtualInventoryPosition();
      expect(inventory.activeLotsCount, 0);
      expect(inventory.totalWeight.inKg, 0);

      pnl = await h.projections.getBusinessProfitAndLoss(
        fromDate: const BusinessDate(2026, 10, 1),
        toDate: const BusinessDate(2026, 10, 31),
      );
      expect(pnl.totalRevenue.paisa, 72000000);
      expect(pnl.soldCoalCost.paisa, 60000000);
      expect(pnl.shortageCogsAdjustment.paisa, 6000000);
      expect(pnl.totalCogs.paisa, 54000000);
      expect(pnl.grossProfit.paisa, 18000000);
      expect(pnl.recognizedShortageLoss.paisa, 6000000);
      expect(pnl.netOperatingProfit.paisa, 12000000);

      final archiveTotals = await _journalTotals(h.db);
      expect(archiveTotals.debits, archiveTotals.credits);
      expect(
        (await h.db.select(h.db.syncOutbox).get())
            .where((row) => row.eventType == CorrectionHistoryOutbox.eventType)
            .length,
        1,
      );
    });
  });
}
