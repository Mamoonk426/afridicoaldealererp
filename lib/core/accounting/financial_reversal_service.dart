import 'package:drift/drift.dart';

import '../database/app_database.dart';
import '../database/unit_of_work.dart';
import '../errors/app_failure.dart';
import '../identity/identifiers.dart';
import '../identity/uuid_service.dart';
import '../types/business_date.dart';
import '../types/pkr_amount.dart';
import 'journal_draft.dart';
import 'period_management_service.dart';

/// A requested correction or cancellation of one posted journal entry (CT-056 / INV-04).
class FinancialReversalRequest {
  const FinancialReversalRequest({
    required this.originalEntryId,
    required this.reason,
    this.replacement,
    this.postingDate,
  });

  final JournalEntryId originalEntryId;
  final String reason;

  /// Optional replacement draft. If omitted or empty, the operation executes a pure reversal
  /// (inverse legs only), completely canceling the financial effect of the original transaction.
  final JournalEntryDraft? replacement;

  /// Optional correction date. If omitted, the original date is used while its
  /// period remains open; if the original period is closed, the current open date is used.
  final BusinessDate? postingDate;

  void validate() {
    if (reason.trim().isEmpty) {
      throw ArgumentError.value(
        reason,
        'reason',
        'A reversal reason is required.',
      );
    }
    if (reason.trim().length < 5) {
      throw ArgumentError.value(
        reason,
        'reason',
        'Please provide an explanatory reversal reason (at least 5 characters).',
      );
    }
    if (replacement != null && replacement!.lines.isNotEmpty) {
      replacement!.validateBalanced();
    }
  }
}

/// Result of an append-only reversal/reissue operation.
class FinancialReversalResult {
  const FinancialReversalResult({
    required this.originalEntryId,
    required this.reversalEntryId,
    required this.operationId,
    required this.postingDate,
    required this.isClosedPeriodAdjustment,
    required this.hasReplacement,
  });

  final JournalEntryId originalEntryId;
  final JournalEntryId reversalEntryId;
  final OperationId operationId;
  final BusinessDate postingDate;
  final bool isClosedPeriodAdjustment;
  final bool hasReplacement;
}

/// Domain service for executing immutable, append-only financial reversals and reissues (CT-056).
///
/// Invariants (INV-04, FN-05, DT-04):
/// - Posted financial records and journal entries are strictly immutable (enforced by SQLite triggers).
/// - Corrections never mutate or delete historical records.
/// - Posts compensating inverse legs and optional replacement legs in a single balanced atomic journal.
/// - Closed accounting periods are never modified; reversals for closed periods post in the current open period.
/// - Reversal of an already-reversed entry or a reversal entry itself is prohibited.
class FinancialReversalService {
  FinancialReversalService({
    required AppDatabase db,
    UnitOfWork? unitOfWork,
    UuidService? uuidService,
    PeriodManagementService? periodService,
    BusinessDate Function()? today,
  }) : _db = db,
       _unitOfWork = unitOfWork ?? UnitOfWork(db: db, uuidService: uuidService),
       _uuidService = uuidService ?? const UuidService(),
       _periodService = periodService ?? PeriodManagementService(db),
       _today = today ?? BusinessDate.today;

  final AppDatabase _db;
  final UnitOfWork _unitOfWork;
  final UuidService _uuidService;
  final PeriodManagementService _periodService;
  final BusinessDate Function() _today;

  /// Retrieves all posted journal entries that are eligible for reversal.
  /// (Excludes entries that are already reversals, and entries that have already been reversed).
  Future<List<JournalEntry>> getReversibleJournalEntries() async {
    final reversedIdsResult =
        await (_db.selectOnly(_db.journalEntries)
              ..addColumns([_db.journalEntries.reversalOfEntryId])
              ..where(_db.journalEntries.reversalOfEntryId.isNotNull()))
            .get();

    final reversedIds = reversedIdsResult
        .map((row) => row.read(_db.journalEntries.reversalOfEntryId))
        .whereType<String>()
        .toSet();

    final allEntries =
        await (_db.select(_db.journalEntries)
              ..where((entry) => entry.reversalOfEntryId.isNull())
              ..orderBy([
                (entry) => OrderingTerm(
                  expression: entry.accountingDate,
                  mode: OrderingMode.desc,
                ),
                (entry) => OrderingTerm(
                  expression: entry.createdAt,
                  mode: OrderingMode.desc,
                ),
              ]))
            .get();

    return allEntries
        .where((entry) => !reversedIds.contains(entry.id))
        .toList();
  }

  /// Reactive stream of reversible journal entries.
  Stream<List<JournalEntry>> watchReversibleJournalEntries() {
    return _db.select(_db.journalEntries).watch().map((all) {
      final reversedIds = all
          .where((e) => e.reversalOfEntryId != null)
          .map((e) => e.reversalOfEntryId!)
          .toSet();

      final reversible = all
          .where(
            (e) => e.reversalOfEntryId == null && !reversedIds.contains(e.id),
          )
          .toList();

      reversible.sort((a, b) {
        final dateCmp = b.accountingDate.compareTo(a.accountingDate);
        if (dateCmp != 0) return dateCmp;
        return b.createdAt.compareTo(a.createdAt);
      });

      return reversible;
    });
  }

  /// Retrieves all posted lines for a specific journal entry.
  Future<List<JournalLine>> getJournalLines(JournalEntryId entryId) {
    return (_db.select(
      _db.journalLines,
    )..where((line) => line.entryId.equals(entryId.value))).get();
  }

  /// Reactive stream of journal lines for an entry.
  Stream<List<JournalLine>> watchJournalLines(JournalEntryId entryId) {
    return (_db.select(
      _db.journalLines,
    )..where((line) => line.entryId.equals(entryId.value))).watch();
  }

  /// Checks whether the accounting period containing the entry is closed.
  Future<bool> isEntryPeriodClosed(JournalEntry entry) {
    final date = BusinessDate.parse(entry.accountingDate);
    return _periodService.isPeriodClosed(date);
  }

  /// Executes an immutable reversal or reversal-and-reissue workflow (CT-056).
  Future<FinancialReversalResult> reverseAndReissue(
    FinancialReversalRequest request, {
    OperationId? operationId,
  }) async {
    request.validate();

    final original =
        await (_db.select(
              _db.journalEntries,
            )..where((entry) => entry.id.equals(request.originalEntryId.value)))
            .getSingleOrNull();

    if (original == null) {
      throw const ValidationFailure(
        message: 'The selected posted journal entry could not be found.',
      );
    }

    if (original.reversalOfEntryId != null) {
      throw const ValidationFailure(
        message: 'A reversal entry cannot be reversed again.',
      );
    }

    final existingReversal =
        await (_db.select(_db.journalEntries)
              ..where((entry) => entry.reversalOfEntryId.equals(original.id)))
            .getSingleOrNull();

    if (existingReversal != null) {
      throw const ValidationFailure(
        message: 'This journal entry already has a linked reversal/reissue.',
      );
    }

    final originalLines = await (_db.select(
      _db.journalLines,
    )..where((line) => line.entryId.equals(original.id))).get();

    if (originalLines.isEmpty) {
      throw const ValidationFailure(
        message: 'The selected journal entry has no posted lines to reverse.',
      );
    }

    // Period policy verification (CT-056 / FN-05)
    final originalDate = BusinessDate.parse(original.accountingDate);
    final originalPeriodClosed = await _periodService.isPeriodClosed(
      originalDate,
    );
    final requestedDate = request.postingDate;

    if (requestedDate != null) {
      if (await _periodService.isPeriodClosed(requestedDate)) {
        throw LockedPeriodFailure(
          periodName: requestedDate.formatIso().substring(0, 7),
          message:
              'Cannot post reversal in closed period (${requestedDate.formatIso().substring(0, 7)}).',
        );
      }
    }

    final postingDate =
        requestedDate ?? (originalPeriodClosed ? _today() : originalDate);

    // If postingDate lands in a closed period (e.g. default today was in closed period), reject
    if (await _periodService.isPeriodClosed(postingDate)) {
      throw LockedPeriodFailure(
        periodName: postingDate.formatIso().substring(0, 7),
        message:
            'Target posting date ${postingDate.formatIso()} is in a closed accounting period. Please select an active open period date.',
      );
    }

    // Build compensating inverse lines: debits become credits, credits become debits
    final inverseLines = originalLines.map((line) {
      final accountType = AccountType.parse(line.accountType);
      if (line.debitPaisa > 0) {
        return JournalLineDraft.credit(
          accountId: line.accountId == null ? null : AccountId(line.accountId!),
          partyId: line.partyId == null ? null : PartyId(line.partyId!),
          accountType: accountType,
          amount: PkrAmount.fromPaisa(line.debitPaisa),
          memo: 'Reversal: ${line.memo ?? 'original leg'}',
        );
      }
      return JournalLineDraft.debit(
        accountId: line.accountId == null ? null : AccountId(line.accountId!),
        partyId: line.partyId == null ? null : PartyId(line.partyId!),
        accountType: accountType,
        amount: PkrAmount.fromPaisa(line.creditPaisa),
        memo: 'Reversal: ${line.memo ?? 'original leg'}',
      );
    }).toList();

    final hasReplacement =
        request.replacement != null && request.replacement!.lines.isNotEmpty;

    final journal = JournalEntryDraft(
      memo: hasReplacement
          ? 'Reversal/reissue of ${original.id}: ${request.reason.trim()}'
          : 'Reversal of ${original.id}: ${request.reason.trim()}',
      reversalOfEntryId: JournalEntryId(original.id),
      lines: [
        ...inverseLines,
        if (hasReplacement) ...request.replacement!.lines,
      ],
    );

    final opId = operationId ?? _uuidService.generateOperationId();

    await _unitOfWork.executeCommand<void>(
      operationId: opId,
      aggregateType: 'journal_entry',
      aggregateId: original.id,
      eventType: hasReplacement
          ? 'FINANCIAL_REVERSAL_REISSUED'
          : 'FINANCIAL_REVERSAL_POSTED',
      accountingDate: postingDate,
      journalEntry: journal,
      payload: {
        'original_entry_id': original.id,
        'original_operation_id': original.operationId,
        'reason': request.reason.trim(),
        'original_accounting_date': original.accountingDate,
        'posting_date': postingDate.formatIso(),
        'closed_period_adjustment': originalPeriodClosed,
        'has_replacement': hasReplacement,
      },
      action: (ctx) async {
        // Domain entity status updates: mark payment vouchers, expense vouchers, drawings if applicable
        await (_db.update(
          _db.paymentVouchers,
        )..where((pv) => pv.operationId.equals(original.operationId))).write(
          PaymentVouchersCompanion(
            isReversed: const Value(true),
            reversalOfId: Value(original.id),
          ),
        );

        await (_db.update(_db.expenseVouchers)
              ..where((ev) => ev.operationId.equals(original.operationId)))
            .write(const ExpenseVouchersCompanion(isReversed: Value(true)));

        await (_db.update(_db.ownerDrawings)
              ..where((od) => od.operationId.equals(original.operationId)))
            .write(const OwnerDrawingsCompanion(isReversed: Value(true)));
      },
    );

    final posted =
        await (_db.select(_db.journalEntries)..where(
              (entry) => entry.operationId.equals(opId.value.toLowerCase()),
            ))
            .getSingle();

    return FinancialReversalResult(
      originalEntryId: request.originalEntryId,
      reversalEntryId: JournalEntryId(posted.id),
      operationId: opId,
      postingDate: postingDate,
      isClosedPeriodAdjustment: originalPeriodClosed,
      hasReplacement: hasReplacement,
    );
  }
}
