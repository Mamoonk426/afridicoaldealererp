import 'package:drift/drift.dart';

import '../../../core/accounting/journal_draft.dart';
import '../../../core/database/app_database.dart';
import '../../../core/database/unit_of_work.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/identity/identifiers.dart';
import '../../../core/identity/uuid_service.dart';
import '../../../core/types/business_date.dart';
import '../../../core/types/pkr_amount.dart';
import '../../../core/types/weight_mt.dart';
import '../models/delivery_draft.dart';
import '../models/delivery_record.dart';
import '../models/delivery_status.dart';

/// Domain service for confirming and managing physical destination deliveries (CT-062).
///
/// Invariants (PRD-OPS-02 / OP-02 / OP-04 / CT-062 Acceptance):
/// - Records dealer-confirmed delivered quantity and actual delivery date.
/// - Sale finalization confirms delivery using the manually entered delivered weight.
/// - Retains immutable delivery history; append-only outbox operations.
/// - Does not alter financial ledgers or sale pricing without explicit commercial review.
class DeliveryService {
  DeliveryService({
    required AppDatabase db,
    UnitOfWork? unitOfWork,
    UuidService? uuidService,
  }) : _db = db,
       _uuidService = uuidService ?? const UuidService(),
       _unitOfWork = unitOfWork ?? UnitOfWork(db: db, uuidService: uuidService);

  final AppDatabase _db;
  final UnitOfWork _unitOfWork;
  final UuidService _uuidService;

  /// Records manual confirmation of delivery by the dealer (CT-062).
  Future<DeliveryRecord> confirmDelivery({
    required DeliveryDraft draft,
    OperationId? operationId,
  }) async {
    // 1. Validate form invariants
    draft.validate();

    // 2. Validate target deal exists and is not uncommitted draft
    final deal =
        await (_db.select(_db.deals)
              ..where((tbl) => tbl.id.equals(draft.dealId.value.toLowerCase())))
            .getSingleOrNull();

    if (deal == null) {
      throw ValidationFailure(
        fieldName: 'dealId',
        message: 'Target deal "${draft.dealId.value}" does not exist.',
      );
    }

    if (deal.status == 'draft') {
      throw const ValidationFailure(
        fieldName: 'dealId',
        message: 'Cannot confirm delivery for an unposted draft deal. Purchase must be confirmed first.',
      );
    }

    final previous = await getDeliveryForDeal(draft.dealId);
    if (previous != null) {
      throw const ValidationFailure(
        fieldName: 'dealId',
        message: 'Delivery has already been confirmed for this deal. Use an auditable correction for changes.',
      );
    }

    // 3. Derive physical delivery variance / shortage compared to purchase loading weight
    final purchase =
        await (_db.select(_db.purchases)..where(
              (tbl) => tbl.dealId.equals(draft.dealId.value.toLowerCase()),
            ))
            .getSingleOrNull();

    int shortageKg = 0;
    if (purchase != null) {
      final expectedKg = purchase.purchasedWeightKg;
      if (expectedKg > draft.deliveredWeight.inKg) {
        shortageKg = expectedKg - draft.deliveredWeight.inKg;
      }
    }

    // Status derivation: if shortage detected and draft was plain confirmed, update to deliveredWithShortage
    var status = draft.status;
    if (shortageKg > 0 && status == DeliveryStatus.confirmed) {
      status = DeliveryStatus.deliveredWithShortage;
    }

    final deliveryId = _uuidService.generate();
    final opId = operationId ?? OperationId(_uuidService.generate());
    final now = DateTime.now();

    // 4. Atomically commit delivery record & sync outbox event via UnitOfWork
    await _unitOfWork.executeCommand(
      operationId: opId,
      aggregateType: 'deal',
      aggregateId: draft.dealId.value.toLowerCase(),
      eventType: 'deal.delivery_confirmed',
      accountingDate: draft.deliveryDate,
      payload: {
        'deliveryId': deliveryId,
        'dealId': draft.dealId.value.toLowerCase(),
        'dealNumber': deal.dealNumber,
        'deliveredWeightKg': draft.deliveredWeight.inKg,
        'shortageKg': shortageKg,
        'deliveryDate': draft.deliveryDate.formatIso(),
        'status': status.dbValue,
        'receiverName': draft.receiverName?.trim(),
        'destinationLocation': draft.destinationLocation?.trim(),
        'receivingSlipNumber': draft.receivingSlipNumber?.trim(),
        'notes': draft.notes?.trim(),
        'confirmedAt': now.toIso8601String(),
      },
      action: (context) async {
        await context.db
            .into(context.db.deliveries)
            .insert(
              DeliveriesCompanion.insert(
                id: deliveryId,
                dealId: draft.dealId.value.toLowerCase(),
                deliveredWeightKg: draft.deliveredWeight.inKg,
                shortageKg: Value(shortageKg),
                deliveryDate: draft.deliveryDate.formatIso(),
                status: status.dbValue,
                receiverName: Value(draft.receiverName?.trim()),
                destinationLocation: Value(draft.destinationLocation?.trim()),
                receivingSlipNumber: Value(draft.receivingSlipNumber?.trim()),
                notes: Value(draft.notes?.trim()),
                confirmedAt: now,
                createdAt: now,
              ),
            );
      },
    );

    return DeliveryRecord(
      id: DeliveryId(deliveryId),
      dealId: draft.dealId,
      dealNumber: deal.dealNumber,
      deliveredWeight: draft.deliveredWeight,
      shortage: WeightMt.fromKg(shortageKg),
      deliveryDate: draft.deliveryDate,
      status: status,
      receiverName: draft.receiverName?.trim(),
      destinationLocation: draft.destinationLocation?.trim(),
      receivingSlipNumber: draft.receivingSlipNumber?.trim(),
      notes: draft.notes?.trim(),
      confirmedAt: now,
      createdAt: now,
    );
  }

  /// Appends a corrected delivery record without editing the original delivery.
  ///
  /// Used by sale corrections when the corrected sold weight changes the
  /// physical delivered quantity. The previous delivery remains in history and
  /// the new delivery becomes the latest record for the deal.
  Future<DeliveryRecord> recordCorrectedDelivery({
    required DeliveryDraft draft,
    String? previousDeliveryId,
    OperationId? operationId,
  }) async {
    draft.validate();

    final deal =
        await (_db.select(_db.deals)
              ..where((tbl) => tbl.id.equals(draft.dealId.value.toLowerCase())))
            .getSingleOrNull();
    if (deal == null) {
      throw ValidationFailure(
        fieldName: 'dealId',
        message: 'Target deal "${draft.dealId.value}" does not exist.',
      );
    }
    if (deal.status == 'draft' || deal.isReversed) {
      throw const ValidationFailure(
        fieldName: 'dealId',
        message: 'Cannot correct a delivery for an unposted or reversed deal.',
      );
    }

    final latestDelivery = await getDeliveryForDeal(draft.dealId);
    if (previousDeliveryId == null) {
      if (latestDelivery == null) {
        throw const ValidationFailure(
          fieldName: 'dealId',
          message: 'No original delivery exists to correct for this deal.',
        );
      }
    } else {
      final explicitPrevious = await (_db.select(
        _db.deliveries,
      )..where((tbl) => tbl.id.equals(previousDeliveryId))).getSingleOrNull();
      if (explicitPrevious == null) {
        throw const ValidationFailure(
          fieldName: 'dealId',
          message: 'No original delivery exists to correct for this deal.',
        );
      }
    }
    final previousId = previousDeliveryId ?? latestDelivery!.id.value;

    final purchase =
        await (_db.select(_db.purchases)..where(
              (tbl) => tbl.dealId.equals(draft.dealId.value.toLowerCase()),
            ))
            .getSingleOrNull();

    var shortageKg = 0;
    if (purchase != null &&
        purchase.purchasedWeightKg > draft.deliveredWeight.inKg) {
      shortageKg = purchase.purchasedWeightKg - draft.deliveredWeight.inKg;
    }

    var status = draft.status;
    if (shortageKg > 0 && status == DeliveryStatus.confirmed) {
      status = DeliveryStatus.deliveredWithShortage;
    }

    final deliveryId = _uuidService.generate();
    final opId = operationId ?? OperationId(_uuidService.generate());
    final rawNow = DateTime.now();
    final nextSecond = latestDelivery?.confirmedAt.add(
      const Duration(seconds: 1),
    );
    final now = nextSecond != null && !rawNow.isAfter(nextSecond)
        ? nextSecond
        : rawNow;

    await _unitOfWork.executeCommand(
      operationId: opId,
      aggregateType: 'deal',
      aggregateId: draft.dealId.value.toLowerCase(),
      eventType: 'deal.delivery_confirmed',
      accountingDate: draft.deliveryDate,
      payload: {
        'deliveryId': deliveryId,
        'dealId': draft.dealId.value.toLowerCase(),
        'dealNumber': deal.dealNumber,
        'deliveredWeightKg': draft.deliveredWeight.inKg,
        'shortageKg': shortageKg,
        'deliveryDate': draft.deliveryDate.formatIso(),
        'status': status.dbValue,
        'receiverName': draft.receiverName?.trim(),
        'destinationLocation': draft.destinationLocation?.trim(),
        'receivingSlipNumber': draft.receivingSlipNumber?.trim(),
        'notes': draft.notes?.trim(),
        'correctsDeliveryId': previousId,
        'confirmedAt': now.toIso8601String(),
      },
      action: (context) async {
        await context.db
            .into(context.db.deliveries)
            .insert(
              DeliveriesCompanion.insert(
                id: deliveryId,
                dealId: draft.dealId.value.toLowerCase(),
                deliveredWeightKg: draft.deliveredWeight.inKg,
                shortageKg: Value(shortageKg),
                deliveryDate: draft.deliveryDate.formatIso(),
                status: status.dbValue,
                receiverName: Value(draft.receiverName?.trim()),
                destinationLocation: Value(draft.destinationLocation?.trim()),
                receivingSlipNumber: Value(draft.receivingSlipNumber?.trim()),
                notes: Value(draft.notes?.trim()),
                confirmedAt: now,
                createdAt: now,
              ),
            );
      },
    );

    return DeliveryRecord(
      id: DeliveryId(deliveryId),
      dealId: draft.dealId,
      dealNumber: deal.dealNumber,
      deliveredWeight: draft.deliveredWeight,
      shortage: WeightMt.fromKg(shortageKg),
      deliveryDate: draft.deliveryDate,
      status: status,
      receiverName: draft.receiverName?.trim(),
      destinationLocation: draft.destinationLocation?.trim(),
      receivingSlipNumber: draft.receivingSlipNumber?.trim(),
      notes: draft.notes?.trim(),
      confirmedAt: now,
      createdAt: now,
    );
  }

  /// Reviews and approves a delivery shortage, posting the double-entry accounting voucher (CT-063 / CT-064).
  ///
  /// Invariants (PRD-OPS-03, OP-04, OP-05, CT-063, CT-064):
  /// - Dealer bears physical shortage loss: party balances (supplier & customer) remain strictly unchanged.
  /// - Loss is valued at attributable purchase cost per MT: `shortageKg * purchase.ratePerMtPaisa / 1000`.
  /// - If sale was finalized, reclassifies attributable cost from COGS to Shortage Loss to prevent duplicate expense.
  /// - If sale is pending, reduces Virtual Inventory asset leg.
  /// - Updates delivery status to [DeliveryStatus.shortageApproved].
  /// - All state mutations and outbox event commit atomically via [UnitOfWork].
  Future<void> approveShortage({
    required DeliveryId deliveryId,
    required BusinessDate reviewDate,
    String? notes,
    OperationId? operationId,
  }) async {
    // 1. Fetch delivery record
    final delivery =
        await (_db.select(_db.deliveries)
              ..where((tbl) => tbl.id.equals(deliveryId.value.toLowerCase())))
            .getSingleOrNull();

    if (delivery == null) {
      throw ValidationFailure(
        fieldName: 'deliveryId',
        message: 'Delivery record with ID "$deliveryId" not found.',
      );
    }

    if (delivery.shortageKg <= 0) {
      throw const ValidationFailure(
        fieldName: 'shortageKg',
        message: 'Cannot approve shortage on a delivery with zero variance.',
      );
    }

    if (delivery.status == DeliveryStatus.shortageApproved.dbValue) {
      throw const ValidationFailure(
        fieldName: 'status',
        message:
            'Shortage for this delivery has already been approved and posted.',
      );
    }

    // 2. Fetch associated deal & purchase for cost basis
    final deal =
        await (_db.select(_db.deals)
              ..where((tbl) => tbl.id.equals(delivery.dealId.toLowerCase())))
            .getSingleOrNull();

    if (deal == null) {
      throw ValidationFailure(
        fieldName: 'dealId',
        message: 'Deal with ID "${delivery.dealId}" not found.',
      );
    }

    final purchase =
        await (_db.select(
              _db.purchases,
            )..where((tbl) => tbl.dealId.equals(delivery.dealId.toLowerCase())))
            .getSingleOrNull();

    if (purchase == null) {
      throw const ValidationFailure(
        fieldName: 'purchase',
        message: 'Purchase record not found for deal. Cannot determine shortage cost basis.',
      );
    }

    // 3. Compute attributable purchase cost basis (PRD-OPS-03 / CT-064)
    final shortageKg = delivery.shortageKg;
    final shortageMt = shortageKg / 1000.0;
    final purchaseRatePerMtPaisa = purchase.ratePaisaPerMt;
    final shortageCostPaisa = (shortageKg * purchaseRatePerMtPaisa / 1000)
        .round();

    // 4. Check if sale is finalized on this deal (determines Credit leg: COGS reclass vs Virtual Inventory)
    final sale =
        await (_db.select(_db.sales)..where(
              (tbl) =>
                  tbl.dealId.equals(delivery.dealId.toLowerCase()) &
                  tbl.status.equals('finalized'),
            ))
            .getSingleOrNull();
    final isSaleFinalized = sale != null;

    // 5. Construct double-entry journal lines
    final journalLines = <JournalLineDraft>[
      // Debit: Operational Expense / Loss on Transit Shortage
      JournalLineDraft.debit(
        accountType: AccountType.expense,
        amount: PkrAmount.fromPaisa(shortageCostPaisa),
        memo:
            'Recognized transit shortage loss: ${deal.dealNumber} (${shortageMt.toStringAsFixed(3)} MT)',
      ),
      // Credit: Reclassify from COGS if sold (OP-05), or reduce Virtual Inventory if unsold
      if (isSaleFinalized)
        JournalLineDraft.credit(
          accountType: AccountType.expense,
          amount: PkrAmount.fromPaisa(shortageCostPaisa),
          memo: 'Reclassify COGS for transit shortage: ${deal.dealNumber}',
        )
      else
        JournalLineDraft.credit(
          accountType: AccountType.asset,
          amount: PkrAmount.fromPaisa(shortageCostPaisa),
          memo:
              'Reduce virtual inventory for transit shortage: ${deal.dealNumber}',
        ),
    ];

    final journalEntry = JournalEntryDraft(
      memo:
          'Shortage recognition voucher: ${deal.dealNumber} [${deal.id}] (${shortageMt.toStringAsFixed(3)} MT @ ${PkrAmount.fromPaisa(purchaseRatePerMtPaisa).format()}/MT)',
      lines: journalLines,
    );

    final opId = operationId ?? OperationId(_uuidService.generate());
    final now = DateTime.now();

    // 6. Commit atomically via UnitOfWork
    await _unitOfWork.executeCommand(
      operationId: opId,
      aggregateType: 'deal',
      aggregateId: delivery.dealId.toLowerCase(),
      eventType: 'deal.shortage_approved',
      accountingDate: reviewDate,
      journalEntry: journalEntry,
      payload: {
        'deliveryId': delivery.id,
        'dealId': delivery.dealId,
        'dealNumber': deal.dealNumber,
        'shortageKg': shortageKg,
        'shortageMt': shortageMt,
        'purchaseRatePerMtPaisa': purchaseRatePerMtPaisa,
        'shortageCostPaisa': shortageCostPaisa,
        'isSaleFinalized': isSaleFinalized,
        'reviewDate': reviewDate.formatIso(),
        'approvedAt': now.toIso8601String(),
        'notes': notes?.trim(),
      },
      action: (context) async {
        // Update delivery status in SQLite
        await (context.db.update(
          context.db.deliveries,
        )..where((tbl) => tbl.id.equals(delivery.id))).write(
          DeliveriesCompanion(
            status: Value(DeliveryStatus.shortageApproved.dbValue),
            notes: notes != null && notes.trim().isNotEmpty
                ? Value(
                    '${delivery.notes ?? ""}\n[Shortage Review Approved ${reviewDate.formatIso()}]: ${notes.trim()}'
                        .trim(),
                  )
                : const Value.absent(),
          ),
        );
      },
    );
  }

  /// Fetches the latest delivery record for a deal, or null if unconfirmed.
  Future<DeliveryRecord?> getDeliveryForDeal(DealId dealId) async {
    final query =
        _db.select(_db.deliveries).join([
            innerJoin(_db.deals, _db.deals.id.equalsExp(_db.deliveries.dealId)),
          ])
          ..where(_db.deliveries.dealId.equals(dealId.value.toLowerCase()))
          ..orderBy([OrderingTerm.desc(_db.deliveries.confirmedAt)])
          ..limit(1);

    final row = await query.getSingleOrNull();
    if (row == null) return null;

    final entity = row.readTable(_db.deliveries);
    final deal = row.readTable(_db.deals);
    return DeliveryRecord.fromEntity(entity, dealNumber: deal.dealNumber);
  }

  /// Observes stream of the delivery record for a deal.
  Stream<DeliveryRecord?> watchDeliveryForDeal(DealId dealId) {
    final query =
        _db.select(_db.deliveries).join([
            innerJoin(_db.deals, _db.deals.id.equalsExp(_db.deliveries.dealId)),
          ])
          ..where(_db.deliveries.dealId.equals(dealId.value.toLowerCase()))
          ..orderBy([OrderingTerm.desc(_db.deliveries.confirmedAt)])
          ..limit(1);

    return query.watch().map((rows) {
      if (rows.isEmpty) return null;
      final entity = rows.first.readTable(_db.deliveries);
      final deal = rows.first.readTable(_db.deals);
      return DeliveryRecord.fromEntity(entity, dealNumber: deal.dealNumber);
    });
  }

  /// Fetches all delivery records across all deals.
  Future<List<DeliveryRecord>> getAllDeliveries() async {
    final query = _db.select(_db.deliveries).join([
      innerJoin(_db.deals, _db.deals.id.equalsExp(_db.deliveries.dealId)),
    ])..orderBy([OrderingTerm.desc(_db.deliveries.confirmedAt)]);

    final rows = await query.get();
    return rows.map((row) {
      final entity = row.readTable(_db.deliveries);
      final deal = row.readTable(_db.deals);
      return DeliveryRecord.fromEntity(entity, dealNumber: deal.dealNumber);
    }).toList();
  }

  /// Observes stream of all delivery records across all deals.
  Stream<List<DeliveryRecord>> watchAllDeliveries() {
    final query = _db.select(_db.deliveries).join([
      innerJoin(_db.deals, _db.deals.id.equalsExp(_db.deliveries.dealId)),
    ])..orderBy([OrderingTerm.desc(_db.deliveries.confirmedAt)]);

    return query.watch().map((rows) {
      return rows.map((row) {
        final entity = row.readTable(_db.deliveries);
        final deal = row.readTable(_db.deals);
        return DeliveryRecord.fromEntity(entity, dealNumber: deal.dealNumber);
      }).toList();
    });
  }
}
