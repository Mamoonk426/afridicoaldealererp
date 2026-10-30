import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/unit_of_work.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/identity/identifiers.dart';
import '../../../core/identity/uuid_service.dart';
import '../../../core/types/weight_mt.dart';
import '../models/delivery_draft.dart';
import '../models/delivery_record.dart';
import '../models/delivery_status.dart';

/// Domain service for confirming and managing physical destination deliveries (CT-062).
///
/// Invariants (PRD-OPS-02 / OP-02 / OP-04 / CT-062 Acceptance):
/// - Records dealer-confirmed delivered quantity and actual delivery date.
/// - Finalizing a sale alone NEVER manufactures or assumes a Delivered status.
/// - Retains immutable delivery history; append-only outbox operations.
/// - Does not alter financial ledgers or sale pricing without explicit commercial review.
class DeliveryService {
  DeliveryService({
    required AppDatabase db,
    UnitOfWork? unitOfWork,
    UuidService? uuidService,
  })  : _db = db,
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
    final deal = await (_db.select(_db.deals)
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

    // 3. Derive physical delivery variance / shortage compared to purchase loading weight
    final purchase = await (_db.select(_db.purchases)
          ..where((tbl) => tbl.dealId.equals(draft.dealId.value.toLowerCase())))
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
        await context.db.into(context.db.deliveries).insert(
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

  /// Fetches the latest delivery record for a deal, or null if unconfirmed.
  Future<DeliveryRecord?> getDeliveryForDeal(DealId dealId) async {
    final query = _db.select(_db.deliveries).join([
      innerJoin(
        _db.deals,
        _db.deals.id.equalsExp(_db.deliveries.dealId),
      ),
    ])..where(_db.deliveries.dealId.equals(dealId.value.toLowerCase()))
      ..orderBy([
        OrderingTerm.desc(_db.deliveries.confirmedAt),
      ])
      ..limit(1);

    final row = await query.getSingleOrNull();
    if (row == null) return null;

    final entity = row.readTable(_db.deliveries);
    final deal = row.readTable(_db.deals);
    return DeliveryRecord.fromEntity(entity, dealNumber: deal.dealNumber);
  }

  /// Observes stream of the delivery record for a deal.
  Stream<DeliveryRecord?> watchDeliveryForDeal(DealId dealId) {
    final query = _db.select(_db.deliveries).join([
      innerJoin(
        _db.deals,
        _db.deals.id.equalsExp(_db.deliveries.dealId),
      ),
    ])..where(_db.deliveries.dealId.equals(dealId.value.toLowerCase()))
      ..orderBy([
        OrderingTerm.desc(_db.deliveries.confirmedAt),
      ])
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
      innerJoin(
        _db.deals,
        _db.deals.id.equalsExp(_db.deliveries.dealId),
      ),
    ])..orderBy([
        OrderingTerm.desc(_db.deliveries.confirmedAt),
      ]);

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
      innerJoin(
        _db.deals,
        _db.deals.id.equalsExp(_db.deliveries.dealId),
      ),
    ])..orderBy([
        OrderingTerm.desc(_db.deliveries.confirmedAt),
      ]);

    return query.watch().map((rows) {
      return rows.map((row) {
        final entity = row.readTable(_db.deliveries);
        final deal = row.readTable(_db.deals);
        return DeliveryRecord.fromEntity(entity, dealNumber: deal.dealNumber);
      }).toList();
    });
  }
}
