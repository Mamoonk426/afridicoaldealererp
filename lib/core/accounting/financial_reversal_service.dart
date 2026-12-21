import 'dart:convert';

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
    this.warning,
  });

  final JournalEntryId originalEntryId;
  final JournalEntryId reversalEntryId;
  final OperationId operationId;
  final BusinessDate postingDate;
  final bool isClosedPeriodAdjustment;
  final bool hasReplacement;
  final String? warning;
}

/// A reviewable list of the remaining original postings for a deal.
class CompleteDealReversalPreview {
  CompleteDealReversalPreview({
    required this.dealNumber,
    required List<JournalEntry> entries,
    required List<String> descriptions,
    required this.hasCashMovements,
  }) : entries = List.unmodifiable(entries),
       descriptions = List.unmodifiable(descriptions);

  final String dealNumber;
  final List<JournalEntry> entries;
  final List<String> descriptions;
  final bool hasCashMovements;
}

enum ReversalDomainType {
  purchase,
  sale,
  paymentVoucher,
  expenseVoucher,
  ownerDrawing,
  shortage,
  journalOnly,
}

/// Read-only description of the domain record affected by a journal reversal.
class FinancialReversalImpact {
  const FinancialReversalImpact({
    required this.type,
    required this.entityId,
    this.dealId,
    this.dealNumber,
  });

  final ReversalDomainType type;
  final String entityId;
  final String? dealId;
  final String? dealNumber;

  bool get affectsDeal =>
      type == ReversalDomainType.purchase || type == ReversalDomainType.sale;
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

  Future<FinancialReversalImpact> getReversalImpact(JournalEntry entry) async {
    return _resolveDomainTarget(entry.operationId);
  }

  /// Include previously sale-reversed deals whose original purchase remains
  /// posted. Fully cancelled purchases and drafts are not eligible.
  Future<List<Deal>> getCompleteDealReversalCandidates() async {
    final purchases = await (_db.select(
      _db.purchases,
    )..where((row) => row.status.equals('posted'))).get();
    final ids = purchases.map((row) => row.dealId).toSet();
    final deals = await _db.select(_db.deals).get();
    return deals
        .where((deal) => ids.contains(deal.id) && deal.status != 'draft')
        .toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  /// Build a conservative plan using explicit deal and operation references.
  /// Mixed expense vouchers and ambiguous historical postings require review.
  Future<CompleteDealReversalPreview> previewCompleteDealReversal(
    DealId dealId,
  ) async {
    final id = dealId.value.toLowerCase();
    final deal = await (_db.select(
      _db.deals,
    )..where((row) => row.id.equals(id))).getSingleOrNull();
    final purchase = await (_db.select(
      _db.purchases,
    )..where((row) => row.dealId.equals(id))).getSingleOrNull();
    if (deal == null || purchase == null || purchase.status != 'posted') {
      throw const ValidationFailure(
        message: 'This deal has no active recorded purchase to cancel.',
      );
    }

    final journals = await _db.select(_db.journalEntries).get();
    final entries = <JournalEntry>[];
    final descriptions = <String>[];
    var hasCashMovements = false;

    Future<void> collect(
      String? operationId,
      String label, {
      bool? alreadyReversed,
      bool cash = false,
    }) async {
      final originals = journals
          .where(
            (entry) =>
                entry.operationId == operationId &&
                entry.reversalOfEntryId == null,
          )
          .toList();
      if (operationId == null || originals.length != 1) {
        throw ValidationFailure(
          message:
              'Cannot identify the original posting for $label. Review the deal first.',
        );
      }
      final original = originals.single;
      final previous = journals
          .where((entry) => entry.reversalOfEntryId == original.id)
          .toList();
      if (previous.isNotEmpty) {
        if (previous.length != 1 ||
            alreadyReversed == false ||
            !await _isPureInverse(original, previous.single)) {
          throw ValidationFailure(
            message:
                'An earlier correction for $label needs review before cancelling this deal.',
          );
        }
        return;
      }
      if (alreadyReversed == true) {
        throw ValidationFailure(
          message:
              'The reversal record for $label is missing. Review the deal first.',
        );
      }
      if ((await getJournalLines(JournalEntryId(original.id))).isEmpty) {
        throw ValidationFailure(
          message: 'The posting for $label has no journal lines.',
        );
      }
      if (entries.any((entry) => entry.id == original.id)) {
        throw ValidationFailure(
          message: 'Duplicate posting reference for $label.',
        );
      }
      entries.add(original);
      descriptions.add(label);
      if (cash) hasCashMovements = true;
    }

    final payments = await (_db.select(
      _db.paymentVouchers,
    )..where((row) => row.dealId.equals(id))).get();
    for (final payment in payments) {
      await collect(
        payment.operationId,
        payment.voucherType == 'party_receipt_received'
            ? 'Customer payment received'
            : 'Supplier payment made',
        alreadyReversed: payment.isReversed,
        cash: true,
      );
    }

    final expenseLines = await (_db.select(
      _db.expenseLines,
    )..where((row) => row.dealId.equals(id))).get();
    final expenseIds = expenseLines.map((row) => row.expenseVoucherId).toSet();
    for (final voucherId in expenseIds) {
      final voucher = await (_db.select(
        _db.expenseVouchers,
      )..where((row) => row.id.equals(voucherId))).getSingle();
      final lines = await (_db.select(
        _db.expenseLines,
      )..where((row) => row.expenseVoucherId.equals(voucherId))).get();
      if (!voucher.isReversed && lines.any((line) => line.dealId != id)) {
        throw const ValidationFailure(
          message: 'An expense is shared with another deal or general expenses. Correct that expense separately first.',
        );
      }
      await collect(
        voucher.operationId,
        'Deal expense / transport payment',
        alreadyReversed: voucher.isReversed,
        cash: voucher.settlementMode != 'on_account',
      );
    }

    // Shortage journals do not have a dedicated operation ID on Deliveries.
    // Their canonical memo contains the immutable deal ID; the legacy format
    // used the unique local deal number. Fail closed if an approved shortage
    // has no unambiguous matching original posting.
    final shortagePrefix = 'Shortage recognition voucher: ${deal.dealNumber}';
    final shortages = journals
        .where(
          (entry) =>
              entry.reversalOfEntryId == null &&
              ((entry.memo?.startsWith('$shortagePrefix [$id] (') ?? false) ||
                  (entry.memo?.startsWith('$shortagePrefix (') ?? false)),
        )
        .toList();
    final approvedDeliveries =
        await (_db.select(_db.deliveries)..where(
              (row) =>
                  row.dealId.equals(id) &
                  row.status.equals('shortage_approved'),
            ))
            .get();
    if (shortages.length != approvedDeliveries.length) {
      throw const ValidationFailure(
        message: 'The shortage records cannot be matched safely. Review them before cancelling this deal.',
      );
    }
    for (final shortage in shortages) {
      await collect(shortage.operationId, 'Coal shortage adjustment');
    }

    final sales = await (_db.select(
      _db.sales,
    )..where((row) => row.dealId.equals(id))).get();
    for (final sale in sales.where((sale) => sale.status != 'draft')) {
      await collect(
        sale.operationId,
        'Coal sale',
        alreadyReversed: sale.status == 'reversed',
      );
    }
    // Always reverse the purchase last: it releases inventory permanently.
    await collect(
      purchase.operationId,
      'Coal purchase',
      alreadyReversed: false,
    );

    return CompleteDealReversalPreview(
      dealNumber: deal.dealNumber,
      entries: entries,
      descriptions: descriptions,
      hasCashMovements: hasCashMovements,
    );
  }

  Future<bool> _isPureInverse(
    JournalEntry original,
    JournalEntry reversal,
  ) async {
    List<String> signature(List<JournalLine> lines, {bool inverse = false}) =>
        lines
            .map(
              (line) => jsonEncode([
                line.accountId,
                line.partyId,
                line.accountType,
                inverse ? line.creditPaisa : line.debitPaisa,
                inverse ? line.debitPaisa : line.creditPaisa,
              ]),
            )
            .toList()
          ..sort();
    final originalLines = await getJournalLines(JournalEntryId(original.id));
    final reversalLines = await getJournalLines(JournalEntryId(reversal.id));
    return originalLines.isNotEmpty &&
        jsonEncode(signature(originalLines, inverse: true)) ==
            jsonEncode(signature(reversalLines));
  }

  /// Cancel every remaining linked posting in one local SQLite transaction.
  /// Each compensating journal uses the established, replayable reversal
  /// protocol. Ordered outbox prerequisites prevent later members (including
  /// purchase cancellation) from being uploaded ahead of earlier ones.
  Future<int> reverseCompleteDeal({
    required DealId dealId,
    required String reason,
    required BusinessDate postingDate,
    required Set<String> reviewedEntryIds,
    required bool cashMovementsConfirmed,
  }) async {
    if (reason.trim().length < 5) {
      throw const ValidationFailure(message: 'Please enter a clear reason.');
    }
    return _db.transaction(() async {
      final preview = await previewCompleteDealReversal(dealId);
      final actualIds = preview.entries.map((entry) => entry.id).toSet();
      if (actualIds.length != reviewedEntryIds.length ||
          !actualIds.containsAll(reviewedEntryIds)) {
        throw const ValidationFailure(
          message: 'Deal records changed. Reopen the review before confirming.',
        );
      }
      if (preview.hasCashMovements && !cashMovementsConfirmed) {
        throw const ValidationFailure(
          message: 'Confirm that the linked money movements were recorded in error or have actually been undone.',
        );
      }
      OperationId? previous;
      for (final entry in preview.entries) {
        final result = await reverseAndReissue(
          FinancialReversalRequest(
            originalEntryId: JournalEntryId(entry.id),
            reason: reason.trim(),
            postingDate: postingDate,
          ),
          completeDealId: dealId,
          previousReversalOperationId: previous,
        );
        previous = result.operationId;
      }
      final activeLots =
          await (_db.select(_db.virtualInventoryLots)..where(
                (row) =>
                    row.dealId.equals(dealId.value.toLowerCase()) &
                    row.isReleased.equals(false),
              ))
              .get();
      if (activeLots.isNotEmpty) {
        throw const ValidationFailure(
          message: 'Inventory is still active. No cancellation was saved.',
        );
      }
      return preview.entries.length;
    });
  }

  /// Contextual actions may correct an expense voucher when all its lines
  /// belong to one deal (or are standalone). Mixed-deal attribution is
  /// intentionally rejected so one correction cannot affect multiple deals.
  Future<FinancialReversalImpact?> getContextualReversalImpact(
    JournalEntry entry,
  ) async {
    final target = await getReversalImpact(entry);
    if (target.type != ReversalDomainType.expenseVoucher) return target;
    final lines = await (_db.select(
      _db.expenseLines,
    )..where((row) => row.expenseVoucherId.equals(target.entityId))).get();
    final dealIds = lines.map((line) => line.dealId).toSet();
    if (dealIds.isEmpty || (dealIds.length == 1 && dealIds.single == null)) {
      return target;
    }
    if (dealIds.length != 1 || dealIds.single == null) return null;
    return FinancialReversalImpact(
      type: target.type,
      entityId: target.entityId,
      dealId: dealIds.single,
    );
  }

  /// Executes an immutable reversal or reversal-and-reissue workflow (CT-056).
  Future<FinancialReversalResult> reverseAndReissue(
    FinancialReversalRequest request, {
    OperationId? operationId,
    DealId? completeDealId,
    OperationId? previousReversalOperationId,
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

    final target = await _resolveDomainTarget(original.operationId);
    final reopenSale =
        target.type == ReversalDomainType.sale && completeDealId == null;
    if (reopenSale) {
      await _validateSaleReopening(target.dealId!, target.entityId);
    }
    if (target.type == ReversalDomainType.purchase && completeDealId == null) {
      final linkedPayments =
          await (_db.select(_db.paymentVouchers)..where(
                (row) =>
                    row.dealId.equals(target.dealId!) &
                    row.isReversed.equals(false),
              ))
              .get();
      final linkedExpenses =
          await (_db.select(_db.expenseLines).join([
                innerJoin(
                  _db.expenseVouchers,
                  _db.expenseVouchers.id.equalsExp(
                    _db.expenseLines.expenseVoucherId,
                  ),
                ),
              ])..where(
                _db.expenseLines.dealId.equals(target.dealId!) &
                    _db.expenseVouchers.isReversed.equals(false),
              ))
              .get();
      final shortages =
          await (_db.select(_db.deliveries)..where(
                (row) =>
                    row.dealId.equals(target.dealId!) &
                    row.status.equals('shortage_approved'),
              ))
              .get();
      final deliveries = await (_db.select(
        _db.deliveries,
      )..where((row) => row.dealId.equals(target.dealId!))).get();
      if (linkedPayments.isNotEmpty ||
          linkedExpenses.isNotEmpty ||
          shortages.isNotEmpty ||
          deliveries.isNotEmpty) {
        throw const ValidationFailure(
          message: 'This purchase has linked payments, expenses, deliveries or shortage adjustments. Use Reverse Complete Deal.',
        );
      }
    }
    if (hasReplacement && target.affectsDeal) {
      throw const ValidationFailure(
        message: 'Purchase and sale corrections require corrected deal terms. Use a full cancellation here, then post the corrected deal through its approved workflow.',
      );
    }
    if (target.type == ReversalDomainType.purchase) {
      final activeSale =
          await (_db.select(_db.sales)..where(
                (sale) =>
                    sale.dealId.equals(target.dealId!) &
                    sale.status.equals('finalized'),
              ))
              .getSingleOrNull();
      if (activeSale != null) {
        throw const ValidationFailure(
          message: 'Reverse the finalized sale before reversing its posted purchase.',
        );
      }
    }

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
      aggregateType: target.affectsDeal ? 'deal' : _aggregateTypeFor(target),
      aggregateId: target.affectsDeal
          ? target.dealId!
          : (target.type == ReversalDomainType.journalOnly
                ? original.id
                : target.entityId),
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
        'domain_target_type': target.type.name,
        'domain_target_id': target.entityId,
        if (reopenSale) 'reopen_sale': true,
        if (completeDealId != null) 'complete_deal_id': completeDealId.value,
        if (previousReversalOperationId != null)
          'previous_reversal_operation_id': previousReversalOperationId.value,
        if (target.dealId != null) 'deal_id': target.dealId,
        if (target.dealNumber != null) 'deal_number': target.dealNumber,
      },
      action: (ctx) async {
        await _applyDomainReversal(
          target,
          reason: request.reason.trim(),
          originalEntryId: original.id,
          reversedAt: DateTime.now(),
          reopenSale: reopenSale,
        );
      },
    );

    final posted =
        await (_db.select(_db.journalEntries)..where(
              (entry) => entry.operationId.equals(opId.value.toLowerCase()),
            ))
            .getSingle();

    String? warning;
    if (target.type == ReversalDomainType.expenseVoucher) {
      final voucher = await (_db.select(
        _db.expenseVouchers,
      )..where((row) => row.id.equals(target.entityId))).getSingleOrNull();
      if (voucher != null &&
          voucher.settlementMode == 'on_account' &&
          voucher.payeePartyId != null) {
        final payeeId = voucher.payeePartyId!;
        final partyLines = await (_db.select(
          _db.journalLines,
        )..where((row) => row.partyId.equals(payeeId))).get();
        var netPaisa = 0;
        for (final line in partyLines) {
          netPaisa += line.debitPaisa - line.creditPaisa;
        }
        if (netPaisa > 0) {
          final payee = await (_db.select(
            _db.parties,
          )..where((row) => row.id.equals(payeeId))).getSingleOrNull();
          final payeeName = payee?.name ?? 'payee';
          final advanceAmount = PkrAmount.fromPaisa(netPaisa).formatPkr();
          warning =
              'Reversed on-account expense for $payeeName. Because payments were already made, $payeeName now has an advance balance of $advanceAmount.';
        }
      }
    }

    return FinancialReversalResult(
      originalEntryId: request.originalEntryId,
      reversalEntryId: JournalEntryId(posted.id),
      operationId: opId,
      postingDate: postingDate,
      isClosedPeriodAdjustment: originalPeriodClosed,
      hasReplacement: hasReplacement,
      warning: warning,
    );
  }

  Future<FinancialReversalImpact> _resolveDomainTarget(
    String operationId,
  ) async {
    final normalized = operationId.toLowerCase();
    final purchase = await (_db.select(
      _db.purchases,
    )..where((row) => row.operationId.equals(normalized))).getSingleOrNull();
    if (purchase != null) {
      final deal = await (_db.select(
        _db.deals,
      )..where((row) => row.id.equals(purchase.dealId))).getSingle();
      return FinancialReversalImpact(
        type: ReversalDomainType.purchase,
        entityId: purchase.id,
        dealId: purchase.dealId,
        dealNumber: deal.dealNumber,
      );
    }

    final sale = await (_db.select(
      _db.sales,
    )..where((row) => row.operationId.equals(normalized))).getSingleOrNull();
    if (sale != null) {
      final deal = await (_db.select(
        _db.deals,
      )..where((row) => row.id.equals(sale.dealId))).getSingle();
      return FinancialReversalImpact(
        type: ReversalDomainType.sale,
        entityId: sale.id,
        dealId: sale.dealId,
        dealNumber: deal.dealNumber,
      );
    }

    final payment = await (_db.select(
      _db.paymentVouchers,
    )..where((row) => row.operationId.equals(normalized))).getSingleOrNull();
    if (payment != null) {
      return FinancialReversalImpact(
        type: ReversalDomainType.paymentVoucher,
        entityId: payment.id,
        dealId: payment.dealId,
      );
    }

    final expense = await (_db.select(
      _db.expenseVouchers,
    )..where((row) => row.operationId.equals(normalized))).getSingleOrNull();
    if (expense != null) {
      return FinancialReversalImpact(
        type: ReversalDomainType.expenseVoucher,
        entityId: expense.id,
      );
    }

    final shortageDelivery = await _resolveShortageDelivery(
      operationId: normalized,
    );
    if (shortageDelivery != null) {
      final deal = await (_db.select(
        _db.deals,
      )..where((row) => row.id.equals(shortageDelivery.dealId))).getSingle();
      return FinancialReversalImpact(
        type: ReversalDomainType.shortage,
        entityId: shortageDelivery.id,
        dealId: shortageDelivery.dealId,
        dealNumber: deal.dealNumber,
      );
    }

    final drawing = await (_db.select(
      _db.ownerDrawings,
    )..where((row) => row.operationId.equals(normalized))).getSingleOrNull();
    if (drawing != null) {
      return FinancialReversalImpact(
        type: ReversalDomainType.ownerDrawing,
        entityId: drawing.id,
      );
    }

    return FinancialReversalImpact(
      type: ReversalDomainType.journalOnly,
      entityId: operationId,
    );
  }

  Future<Delivery?> _resolveShortageDelivery({
    required String operationId,
  }) async {
    final outbox =
        await (_db.select(_db.syncOutbox)..where(
              (row) =>
                  row.operationId.equals(operationId) &
                  row.eventType.equals('deal.shortage_approved'),
            ))
            .getSingleOrNull();
    if (outbox != null) {
      try {
        final payload = jsonDecode(outbox.payloadJson);
        if (payload is Map) {
          final deliveryId = payload['deliveryId']?.toString();
          if (deliveryId != null && deliveryId.isNotEmpty) {
            final delivery = await (_db.select(
              _db.deliveries,
            )..where((row) => row.id.equals(deliveryId))).getSingleOrNull();
            if (delivery != null) return delivery;
          }
        }
      } on FormatException {
        // Fall through to immutable journal memo resolution.
      }
    }

    final original =
        await (_db.select(_db.journalEntries)..where(
              (row) =>
                  row.operationId.equals(operationId) &
                  row.reversalOfEntryId.isNull(),
            ))
            .getSingleOrNull();
    final memo = original?.memo;
    const prefix = 'Shortage recognition voucher: ';
    if (memo == null || !memo.startsWith(prefix)) return null;

    Deal? deal;
    final bracketStart = memo.indexOf(' [');
    if (bracketStart > 0) {
      final bracketEnd = memo.indexOf(']', bracketStart);
      if (bracketEnd > bracketStart) {
        final dealId = memo.substring(bracketStart + 2, bracketEnd);
        deal = await (_db.select(
          _db.deals,
        )..where((row) => row.id.equals(dealId))).getSingleOrNull();
      }
    }
    if (deal == null) {
      final tail = memo.substring(prefix.length);
      final end = tail.indexOf(' (');
      final dealNumber = (end < 0 ? tail : tail.substring(0, end)).trim();
      deal = await (_db.select(
        _db.deals,
      )..where((row) => row.dealNumber.equals(dealNumber))).getSingleOrNull();
    }
    if (deal == null) return null;

    final approved =
        await (_db.select(_db.deliveries)..where(
              (row) =>
                  row.dealId.equals(deal!.id) &
                  row.status.equals('shortage_approved') &
                  row.shortageKg.isBiggerThanValue(0),
            ))
            .get();
    if (approved.isEmpty) return null;
    if (approved.length == 1) return approved.single;
    approved.sort((a, b) => b.confirmedAt.compareTo(a.confirmedAt));
    return approved.first;
  }

  String _aggregateTypeFor(FinancialReversalImpact target) =>
      switch (target.type) {
        ReversalDomainType.paymentVoucher => 'payment_voucher',
        ReversalDomainType.expenseVoucher => 'expense_voucher',
        ReversalDomainType.ownerDrawing => 'owner_drawing',
        ReversalDomainType.shortage => 'deal',
        _ => 'journal_entry',
      };

  /// Avoid reopening a deal whose associated cash movements or cost
  /// adjustments have not yet been resolved.
  Future<void> _validateSaleReopening(String dealId, String saleId) async {
    final deal = await (_db.select(
      _db.deals,
    )..where((row) => row.id.equals(dealId))).getSingleOrNull();
    final purchase = await (_db.select(
      _db.purchases,
    )..where((row) => row.dealId.equals(dealId))).getSingleOrNull();
    final sale = await (_db.select(
      _db.sales,
    )..where((row) => row.id.equals(saleId))).getSingleOrNull();
    final lots = await (_db.select(
      _db.virtualInventoryLots,
    )..where((row) => row.dealId.equals(dealId))).get();
    if (deal?.status != 'completed' ||
        deal?.isReversed != false ||
        purchase?.status != 'posted' ||
        sale?.status != 'finalized' ||
        lots.length != 1 ||
        !lots.single.isReleased) {
      throw const ValidationFailure(
        message: 'This sale cannot be reopened safely. Review the deal first.',
      );
    }
    final receipts =
        await (_db.select(_db.paymentVouchers)..where(
              (row) =>
                  row.dealId.equals(dealId) &
                  row.voucherType.equals('party_receipt_received') &
                  row.isReversed.equals(false),
            ))
            .get();
    if (receipts.isNotEmpty) {
      throw const ValidationFailure(
        message: 'Reverse the linked customer payments first, if the money was returned or recorded by mistake.',
      );
    }
    final shortages =
        await (_db.select(_db.deliveries)..where(
              (row) =>
                  row.dealId.equals(dealId) &
                  row.status.equals('shortage_approved'),
            ))
            .get();
    final expenses =
        await (_db.select(_db.expenseLines).join([
              innerJoin(
                _db.expenseVouchers,
                _db.expenseVouchers.id.equalsExp(
                  _db.expenseLines.expenseVoucherId,
                ),
              ),
            ])..where(
              _db.expenseLines.dealId.equals(dealId) &
                  _db.expenseVouchers.isReversed.equals(false),
            ))
            .get();
    if (shortages.isNotEmpty || expenses.isNotEmpty) {
      throw const ValidationFailure(
        message: 'This sale has approved shortages or linked expenses that need accounting review. Use Reverse Complete Deal only if the whole deal is being cancelled.',
      );
    }
  }

  Future<void> _applyDomainReversal(
    FinancialReversalImpact target, {
    required String reason,
    required String originalEntryId,
    required DateTime reversedAt,
    required bool reopenSale,
  }) async {
    switch (target.type) {
      case ReversalDomainType.purchase:
        await (_db.update(_db.purchases)
              ..where((row) => row.id.equals(target.entityId)))
            .write(const PurchasesCompanion(status: Value('reversed')));
        await (_db.update(
          _db.virtualInventoryLots,
        )..where((row) => row.dealId.equals(target.dealId!))).write(
          const VirtualInventoryLotsCompanion(
            isReleased: Value(true),
            releasedAt: Value(null),
            cogsAmountPaisa: Value(null),
          ),
        );
        await _markDealReversed(target.dealId!, reason, reversedAt);
      case ReversalDomainType.sale:
        if (reopenSale) {
          await _validateSaleReopening(target.dealId!, target.entityId);
        }
        await (_db.update(_db.sales)
              ..where((row) => row.id.equals(target.entityId)))
            .write(const SalesCompanion(status: Value('reversed')));
        await (_db.update(
          _db.virtualInventoryLots,
        )..where((row) => row.dealId.equals(target.dealId!))).write(
          const VirtualInventoryLotsCompanion(
            isReleased: Value(false),
            releasedAt: Value(null),
            cogsAmountPaisa: Value(null),
          ),
        );
        if (reopenSale) {
          await (_db.update(
            _db.deals,
          )..where((row) => row.id.equals(target.dealId!))).write(
            DealsCompanion(
              status: const Value('pending_sale'),
              isReversed: const Value(false),
              reversalReason: const Value(null),
              closedAt: const Value(null),
              updatedAt: Value(reversedAt),
            ),
          );
        } else {
          await _markDealReversed(target.dealId!, reason, reversedAt);
        }
      case ReversalDomainType.paymentVoucher:
        await (_db.update(
          _db.paymentVouchers,
        )..where((row) => row.id.equals(target.entityId))).write(
          PaymentVouchersCompanion(
            isReversed: const Value(true),
            reversalOfId: Value(originalEntryId),
          ),
        );
      case ReversalDomainType.expenseVoucher:
        await (_db.update(_db.expenseVouchers)
              ..where((row) => row.id.equals(target.entityId)))
            .write(const ExpenseVouchersCompanion(isReversed: Value(true)));
      case ReversalDomainType.ownerDrawing:
        await (_db.update(_db.ownerDrawings)
              ..where((row) => row.id.equals(target.entityId)))
            .write(const OwnerDrawingsCompanion(isReversed: Value(true)));
      case ReversalDomainType.shortage:
        final delivery = await (_db.select(
          _db.deliveries,
        )..where((row) => row.id.equals(target.entityId))).getSingleOrNull();
        if (delivery == null) {
          throw const ValidationFailure(
            message: 'The approved shortage delivery could not be found.',
          );
        }
        await (_db.update(
          _db.deliveries,
        )..where((row) => row.id.equals(target.entityId))).write(
          DeliveriesCompanion(
            status: Value(
              delivery.shortageKg > 0 ? 'delivered_with_shortage' : 'confirmed',
            ),
          ),
        );
      case ReversalDomainType.journalOnly:
        break;
    }
  }

  Future<void> _markDealReversed(
    String dealId,
    String reason,
    DateTime reversedAt,
  ) {
    return (_db.update(_db.deals)..where((row) => row.id.equals(dealId))).write(
      DealsCompanion(
        status: const Value('reversed'),
        isReversed: const Value(true),
        reversalReason: Value(reason),
        updatedAt: Value(reversedAt),
        closedAt: Value(reversedAt),
      ),
    );
  }
}
