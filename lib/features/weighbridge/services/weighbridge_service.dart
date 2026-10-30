import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/unit_of_work.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/identity/identifiers.dart';
import '../../../core/identity/uuid_service.dart';
import '../../../core/types/weight_mt.dart';
import '../models/weighment_draft.dart';
import '../models/weighment_record.dart';

/// Domain service for capturing and managing physical weighbridge scale events (CT-061).
///
/// Invariants (PRD-OPS-02, OP-02, OP-04):
/// - Captures actual net weight, date/timestamp, scale source, and slip number.
/// - Validates non-negative net weight and Gross >= Tare.
/// - Computes potential shortage compared to the purchase loading weight.
/// - Pure operational record: commits atomically via UnitOfWork to outbox without
///   generating premature GL postings or auto-marking delivery (CT-061 acceptance).
class WeighbridgeService {
  WeighbridgeService({
    required AppDatabase db,
    UnitOfWork? unitOfWork,
    UuidService? uuidService,
  }) : _db = db,
       _uuidService = uuidService ?? const UuidService(),
       _unitOfWork = unitOfWork ?? UnitOfWork(db: db, uuidService: uuidService);

  final AppDatabase _db;
  final UnitOfWork _unitOfWork;
  final UuidService _uuidService;

  /// Records a verified weighbridge ticket for a specific deal (CT-061).
  Future<WeighmentRecord> recordWeighment({
    required WeighmentDraft draft,
    OperationId? operationId,
  }) async {
    // 1. Validate draft invariants
    draft.validate();
    final netWeight = draft.computeNetWeight();

    // 2. Validate that target deal exists and is not unposted draft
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
        message: 'Cannot record weighbridge slip for an uncommitted draft deal. Purchase must be confirmed first.',
      );
    }

    // 3. Compare with purchased loading weight to derive verified shortage (OP-04)
    final purchase =
        await (_db.select(_db.purchases)..where(
              (tbl) => tbl.dealId.equals(draft.dealId.value.toLowerCase()),
            ))
            .getSingleOrNull();

    int shortageKg = 0;
    if (purchase != null) {
      final expectedKg = purchase.purchasedWeightKg;
      if (expectedKg > netWeight.inKg) {
        shortageKg = expectedKg - netWeight.inKg;
      }
    }

    final weighmentId = _uuidService.generate();
    final opId = operationId ?? OperationId(_uuidService.generate());
    final now = DateTime.now();

    // 4. Atomically commit weighment record & sync outbox event via UnitOfWork
    await _unitOfWork.executeCommand(
      operationId: opId,
      aggregateType: 'deal',
      aggregateId: draft.dealId.value.toLowerCase(),
      eventType: 'deal.weighment_recorded',
      accountingDate: draft.weighmentDate,
      payload: {
        'weighmentId': weighmentId,
        'dealId': draft.dealId.value.toLowerCase(),
        'dealNumber': deal.dealNumber,
        'grossWeightKg': draft.grossWeight?.inKg,
        'tareWeightKg': draft.tareWeight?.inKg,
        'netWeightKg': netWeight.inKg,
        'shortageKg': shortageKg,
        'scaleName': draft.scaleName?.trim(),
        'slipNumber': draft.slipNumber?.trim(),
        'weighmentDate': draft.weighmentDate.formatIso(),
        'recordedAt': now.toIso8601String(),
      },
      action: (context) async {
        await context.db
            .into(context.db.weighments)
            .insert(
              WeighmentsCompanion.insert(
                id: weighmentId,
                dealId: draft.dealId.value.toLowerCase(),
                grossWeightKg: Value(draft.grossWeight?.inKg),
                tareWeightKg: Value(draft.tareWeight?.inKg),
                netWeightKg: netWeight.inKg,
                shortageKg: Value(shortageKg),
                weighmentDate: draft.weighmentDate.formatIso(),
                scaleName: Value(draft.scaleName?.trim()),
                slipNumber: Value(draft.slipNumber?.trim()),
                createdAt: now,
              ),
            );
      },
    );

    return WeighmentRecord(
      id: WeighmentId(weighmentId),
      dealId: draft.dealId,
      dealNumber: deal.dealNumber,
      grossWeight: draft.grossWeight,
      tareWeight: draft.tareWeight,
      netWeight: netWeight,
      shortage: WeightMt.fromKg(shortageKg),
      weighmentDate: draft.weighmentDate,
      scaleName: draft.scaleName?.trim(),
      slipNumber: draft.slipNumber?.trim(),
      createdAt: now,
    );
  }

  /// Fetches all recorded weighments for a given deal.
  Future<List<WeighmentRecord>> getWeighmentsForDeal(DealId dealId) async {
    final query =
        _db.select(_db.weighments).join([
            innerJoin(_db.deals, _db.deals.id.equalsExp(_db.weighments.dealId)),
          ])
          ..where(_db.weighments.dealId.equals(dealId.value.toLowerCase()))
          ..orderBy([OrderingTerm.desc(_db.weighments.createdAt)]);

    final rows = await query.get();
    return rows.map((row) {
      final weighment = row.readTable(_db.weighments);
      final deal = row.readTable(_db.deals);
      return WeighmentRecord.fromEntity(weighment, dealNumber: deal.dealNumber);
    }).toList();
  }

  /// Observes stream of weighments for a given deal.
  Stream<List<WeighmentRecord>> watchWeighmentsForDeal(DealId dealId) {
    final query =
        _db.select(_db.weighments).join([
            innerJoin(_db.deals, _db.deals.id.equalsExp(_db.weighments.dealId)),
          ])
          ..where(_db.weighments.dealId.equals(dealId.value.toLowerCase()))
          ..orderBy([OrderingTerm.desc(_db.weighments.createdAt)]);

    return query.watch().map((rows) {
      return rows.map((row) {
        final weighment = row.readTable(_db.weighments);
        final deal = row.readTable(_db.deals);
        return WeighmentRecord.fromEntity(
          weighment,
          dealNumber: deal.dealNumber,
        );
      }).toList();
    });
  }

  /// Fetches all weighments across all deals ordered by date descending.
  Future<List<WeighmentRecord>> getAllWeighments() async {
    final query = _db.select(_db.weighments).join([
      innerJoin(_db.deals, _db.deals.id.equalsExp(_db.weighments.dealId)),
    ])..orderBy([OrderingTerm.desc(_db.weighments.createdAt)]);

    final rows = await query.get();
    return rows.map((row) {
      final weighment = row.readTable(_db.weighments);
      final deal = row.readTable(_db.deals);
      return WeighmentRecord.fromEntity(weighment, dealNumber: deal.dealNumber);
    }).toList();
  }

  /// Observes stream of all weighments across all deals.
  Stream<List<WeighmentRecord>> watchAllWeighments() {
    final query = _db.select(_db.weighments).join([
      innerJoin(_db.deals, _db.deals.id.equalsExp(_db.weighments.dealId)),
    ])..orderBy([OrderingTerm.desc(_db.weighments.createdAt)]);

    return query.watch().map((rows) {
      return rows.map((row) {
        final weighment = row.readTable(_db.weighments);
        final deal = row.readTable(_db.deals);
        return WeighmentRecord.fromEntity(
          weighment,
          dealNumber: deal.dealNumber,
        );
      }).toList();
    });
  }
}
