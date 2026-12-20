import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/accounting/journal_draft.dart';
import '../../../core/database/app_database.dart' hide Deal, Purchase, Sale;
import '../../../core/database/unit_of_work.dart';
import '../../../core/sync/services/mutable_record_sync.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/identity/device_enrollment_service.dart';
import '../../../core/identity/device_installation.dart';
import '../../../core/identity/identifiers.dart';
import '../../../core/identity/uuid_service.dart';
import '../../../core/sync/models/payload_hash.dart';
import '../../../core/types/business_date.dart';
import '../../../core/types/pkr_amount.dart';
import '../../../core/types/rate_per_mt.dart';
import '../../../core/types/weight_mt.dart';
import '../models/deal.dart';
import '../models/deal_aggregate.dart';
import '../models/deal_purchase.dart';
import '../models/deal_sale.dart';
import '../models/deal_status.dart';
import '../../deliveries/models/delivery_draft.dart';
import '../../deliveries/models/delivery_status.dart';
import '../../deliveries/services/delivery_service.dart';

/// Service managing Deal aggregates, purchase confirmation, and state machine transitions (CT-029, CT-030, CT-033).
///
/// Invariants:
/// - States: [DealStatus.draft] -> [DealStatus.pendingSale] -> [DealStatus.completed] / [DealStatus.reversed].
/// - In Draft state: strictly zero financial journal entries or postings (pure draft).
/// - Exactly one recorded purchase per deal.
/// - At most one active finalized sale with one customer (DL-07: no multi-customer split).
/// - Permanent display reference `D-<device_prefix>-<sequence>` allocated offline with atomic monotonic sequence.
/// - Confirming purchase generates balanced journal (Virtual Inventory debit, Supplier Payable credit) via [UnitOfWork].
class DealService {
  DealService({
    required AppDatabase database,
    required this.uuidService,
    String? dealerId,
    this.deviceEnrollmentService,
    UnitOfWork? unitOfWork,
    SupabaseClient? supabaseClient,
  }) : _db = database,
       _mutable = MutableRecordSync(database),
       _dealerId = dealerId ?? '00000000-0000-0000-0000-000000000001',
       _unitOfWork = unitOfWork ?? UnitOfWork(db: database),
       _supabase = supabaseClient;

  final AppDatabase _db;
  final MutableRecordSync _mutable;
  final UuidService uuidService;
  final String _dealerId;
  final DeviceEnrollmentService? deviceEnrollmentService;
  final UnitOfWork _unitOfWork;
  final SupabaseClient? _supabase;

  String get dealerId => _supabase?.auth.currentUser?.id ?? _dealerId;

  /// Allocates the next permanent [DealNumber] and creates a new Deal in [DealStatus.draft] state (CT-030).
  ///
  /// Invariants:
  /// - Permanent human-facing display reference `D-<device_prefix>-<sequence>`.
  /// - Atomic monotonic increment; zero collision across devices or sessions.
  /// - Draft deals post ZERO rows to the general ledger.
  Future<Deal> createDraftDealWithAllocatedNumber({
    DevicePlatform? targetPlatform,
  }) async {
    final enrollment = deviceEnrollmentService;
    if (enrollment == null) {
      throw StateError(
        'DeviceEnrollmentService must be provided to allocate deal numbers.',
      );
    }
    final dealNumber = await enrollment.allocateNextDealNumber(
      targetPlatform: targetPlatform,
    );
    return createDraftDeal(
      devicePrefix: dealNumber.devicePrefix,
      localSequence: dealNumber.sequence,
      dealNumber: dealNumber.formatted,
    );
  }

  /// Creates a new Deal in [DealStatus.draft] state.
  ///
  /// Invariant: Draft deals post ZERO rows to the general ledger.
  Future<Deal> createDraftDeal({
    required String devicePrefix,
    required int localSequence,
    String? dealNumber,
  }) async {
    final id = uuidService.generateDealId();
    final cleanPrefix = devicePrefix.trim().toUpperCase();
    final formattedNumber =
        dealNumber ??
        'D-$cleanPrefix-${localSequence.toString().padLeft(6, '0')}';

    final now = DateTime.now();

    final deal = Deal(
      id: id,
      dealerId: dealerId,
      dealNumber: formattedNumber,
      devicePrefix: cleanPrefix,
      localSequence: localSequence,
      status: DealStatus.draft,
      isReversed: false,
      createdAt: now,
      updatedAt: now,
    );

    await _db.transaction(() async {
      await _db
          .into(_db.deals)
          .insert(
            DealsCompanion.insert(
              id: deal.id.value,
              dealerId: deal.dealerId,
              dealNumber: deal.dealNumber,
              devicePrefix: deal.devicePrefix,
              localSequence: deal.localSequence,
              status: deal.status.dbValue,
              createdAt: now,
              updatedAt: now,
            ),
          );
      await _queueDraft(deal.id);
    });

    return deal;
  }

  /// Fetches a Deal entity by its unique ID.
  Future<Deal?> getDealById(DealId id) async {
    final rows = await (_db.select(
      _db.deals,
    )..where((d) => d.id.equals(id.value))).get();
    if (rows.isEmpty) return null;
    return _mapDeal(rows.first);
  }

  /// Fetches the complete [DealAggregate] with its associated purchase and sale.
  Future<DealAggregate?> getDealAggregate(DealId id) async {
    final deal = await getDealById(id);
    if (deal == null) return null;

    final purchaseRows = await (_db.select(
      _db.purchases,
    )..where((p) => p.dealId.equals(id.value))).get();
    final saleRows = await (_db.select(
      _db.sales,
    )..where((s) => s.dealId.equals(id.value))).get();

    final purchase = purchaseRows.isEmpty
        ? null
        : _mapPurchase(purchaseRows.first);
    final activeSales = saleRows
        .where((row) => row.status != 'reversed')
        .toList();
    final historicalSales =
        saleRows.where((row) => row.status == 'reversed').toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final sale = activeSales.isNotEmpty
        ? _mapSale(activeSales.single)
        : deal.isReversed && historicalSales.isNotEmpty
        ? _mapSale(historicalSales.first)
        : null;

    final aggregate = DealAggregate(deal: deal, purchase: purchase, sale: sale);
    aggregate.validateInvariants();
    return aggregate;
  }

  /// Streams the complete [DealAggregate] by its unique [DealId].
  Stream<DealAggregate?> watchDealAggregate(DealId id) {
    return (_db.select(_db.deals)..where((d) => d.id.equals(id.value)))
        .watchSingleOrNull()
        .asyncMap((dealRow) async {
          if (dealRow == null) return null;
          return getDealAggregate(id);
        });
  }

  /// Transitions a deal to a new [DealStatus], validating state machine invariants.
  Future<Deal> transitionDealStatus(DealId id, DealStatus targetStatus) async {
    final current = await getDealById(id);
    if (current == null) {
      throw ValidationFailure(message: 'Deal with ID "$id" does not exist.');
    }

    // 1. Validate state machine transition logic
    current.status.transitionTo(targetStatus);

    // 2. Validate structural business invariants for target state
    if (targetStatus == DealStatus.pendingSale) {
      final purchases = await (_db.select(
        _db.purchases,
      )..where((p) => p.dealId.equals(id.value))).get();
      if (purchases.isEmpty) {
        throw const ValidationFailure(
          message: 'Cannot transition deal to pending_sale without a recorded purchase.',
        );
      }
    } else if (targetStatus == DealStatus.completed) {
      final purchases = await (_db.select(
        _db.purchases,
      )..where((p) => p.dealId.equals(id.value))).get();
      if (purchases.isEmpty) {
        throw const ValidationFailure(
          message: 'Cannot complete deal without an associated purchase.',
        );
      }
      final sales =
          await (_db.select(_db.sales)..where(
                (s) => s.dealId.equals(id.value) & s.status.equals('finalized'),
              ))
              .get();
      if (sales.isEmpty) {
        throw const ValidationFailure(
          message: 'Cannot complete deal without a finalized sale.',
        );
      }
    }

    final now = DateTime.now();
    await (_db.update(_db.deals)..where((d) => d.id.equals(id.value))).write(
      DealsCompanion(
        status: Value(targetStatus.dbValue),
        updatedAt: Value(now),
        closedAt: targetStatus == DealStatus.completed
            ? Value(now)
            : const Value.absent(),
      ),
    );

    return current.copyWith(
      status: targetStatus,
      updatedAt: now,
      closedAt: targetStatus == DealStatus.completed ? now : null,
    );
  }

  /// Records a purchase for a deal.
  ///
  /// Invariants:
  /// - Exactly one purchase record permitted per deal (DL-02).
  /// - In Draft state, zero financial postings are made.
  Future<DealPurchase> recordPurchase({
    required DealId dealId,
    required PartyId supplierPartyId,
    TruckId? truckId,
    DriverId? driverId,
    required BusinessDate purchaseDate,
    required WeightMt purchasedWeight,
    required int ratePaisaPerMt,
    String? mineName,
    bool isDraft = true,
  }) async {
    final deal = await getDealById(dealId);
    if (deal == null) {
      throw ValidationFailure(
        message: 'Deal with ID "$dealId" does not exist.',
      );
    }
    if (!purchasedWeight.isPositive) {
      throw const ValidationFailure(
        message: 'Purchased weight must be greater than zero.',
      );
    }
    if (ratePaisaPerMt <= 0) {
      throw const ValidationFailure(
        message: 'Purchase rate must be greater than zero.',
      );
    }

    // Verify supplier party exists in master records
    final supplierRow = await (_db.select(
      _db.parties,
    )..where((p) => p.id.equals(supplierPartyId.value))).get();
    if (supplierRow.isEmpty) {
      throw ValidationFailure(
        message:
            'Supplier party "$supplierPartyId" does not exist in master records.',
      );
    }

    if (truckId != null) {
      final truckRow = await (_db.select(
        _db.trucks,
      )..where((t) => t.id.equals(truckId.value))).get();
      if (truckRow.isEmpty) {
        throw ValidationFailure(
          message: 'Truck "$truckId" does not exist in master records.',
        );
      }
    }

    if (driverId != null) {
      final driverRow = await (_db.select(
        _db.drivers,
      )..where((d) => d.id.equals(driverId.value))).get();
      if (driverRow.isEmpty) {
        throw ValidationFailure(
          message: 'Driver "$driverId" does not exist in master records.',
        );
      }
    }

    // Enforce exactly one recorded purchase per deal
    final existing = await (_db.select(
      _db.purchases,
    )..where((p) => p.dealId.equals(dealId.value))).get();
    if (existing.isNotEmpty) {
      throw const ValidationFailure(
        message: 'A purchase has already been recorded for this deal. Multiple purchases per deal are strictly prohibited.',
      );
    }

    final purchaseId = uuidService.generatePurchaseId();
    final rate = RatePerMt.fromPaisa(ratePaisaPerMt);
    final totalAmount = rate.calculateTotal(purchasedWeight);
    final status = isDraft ? 'draft' : 'posted';
    final now = DateTime.now();

    final purchase = DealPurchase(
      id: purchaseId,
      dealId: dealId,
      supplierPartyId: supplierPartyId,
      truckId: truckId,
      driverId: driverId,
      purchaseDate: purchaseDate,
      purchasedWeight: purchasedWeight,
      ratePaisaPerMt: ratePaisaPerMt,
      totalAmount: totalAmount,
      mineName: mineName?.trim(),
      status: status,
      createdAt: now,
    );

    await _db.transaction(() async {
      await _db
          .into(_db.purchases)
          .insert(
            PurchasesCompanion.insert(
              id: purchase.id.value,
              dealId: purchase.dealId.value,
              supplierPartyId: purchase.supplierPartyId.value,
              truckId: Value(purchase.truckId?.value),
              driverId: Value(purchase.driverId?.value),
              purchaseDate: purchase.purchaseDate.toIsoDate(),
              purchasedWeightKg: purchase.purchasedWeight.inKg,
              ratePaisaPerMt: purchase.ratePaisaPerMt,
              totalAmountPaisa: purchase.totalAmount.paisa,
              mineName: Value(purchase.mineName),
              status: purchase.status,
              createdAt: now,
            ),
          );
      if (isDraft && deal.status == DealStatus.draft) {
        await _queueDraft(dealId);
      }
    });

    return purchase;
  }

  /// Updates an unposted draft purchase (CT-031).
  ///
  /// Invariants:
  /// - Only unposted draft purchases in draft deals may be edited.
  /// - Rate and weight must be strictly positive.
  /// - Preserves immutable DealId and PurchaseId.
  /// - Zero ledger postings or inventory changes.
  Future<DealPurchase> updateDraftPurchase({
    required DealId dealId,
    required PartyId supplierPartyId,
    TruckId? truckId,
    DriverId? driverId,
    required BusinessDate purchaseDate,
    required WeightMt purchasedWeight,
    required int ratePaisaPerMt,
    String? mineName,
  }) async {
    final deal = await getDealById(dealId);
    if (deal == null) {
      throw ValidationFailure(
        message: 'Deal with ID "$dealId" does not exist.',
      );
    }
    if (deal.status != DealStatus.draft) {
      throw const ValidationFailure(
        message: 'Cannot edit a purchase for a deal that has been confirmed or closed.',
      );
    }

    final purchaseRows = await (_db.select(
      _db.purchases,
    )..where((p) => p.dealId.equals(dealId.value))).get();
    if (purchaseRows.isEmpty) {
      throw const ValidationFailure(
        message: 'No purchase record found for this deal to update.',
      );
    }

    final existingRow = purchaseRows.first;
    if (existingRow.status != 'draft') {
      throw const ValidationFailure(
        message: 'Cannot directly edit a committed or posted purchase. Linked reversals required.',
      );
    }

    // Verify supplier party exists in master records
    final supplierRow = await (_db.select(
      _db.parties,
    )..where((p) => p.id.equals(supplierPartyId.value))).get();
    if (supplierRow.isEmpty) {
      throw ValidationFailure(
        message:
            'Supplier party "$supplierPartyId" does not exist in master records.',
      );
    }

    if (truckId != null) {
      final truckRow = await (_db.select(
        _db.trucks,
      )..where((t) => t.id.equals(truckId.value))).get();
      if (truckRow.isEmpty) {
        throw ValidationFailure(
          message: 'Truck "$truckId" does not exist in master records.',
        );
      }
    }

    if (driverId != null) {
      final driverRow = await (_db.select(
        _db.drivers,
      )..where((d) => d.id.equals(driverId.value))).get();
      if (driverRow.isEmpty) {
        throw ValidationFailure(
          message: 'Driver "$driverId" does not exist in master records.',
        );
      }
    }

    if (!purchasedWeight.isPositive) {
      throw const ValidationFailure(
        message: 'Purchased weight must be greater than zero.',
      );
    }
    if (ratePaisaPerMt <= 0) {
      throw const ValidationFailure(
        message: 'Purchase rate must be greater than zero.',
      );
    }

    final rate = RatePerMt.fromPaisa(ratePaisaPerMt);
    final totalAmount = rate.calculateTotal(purchasedWeight);

    await _db.transaction(() async {
      await (_db.update(
        _db.purchases,
      )..where((p) => p.id.equals(existingRow.id))).write(
        PurchasesCompanion(
          supplierPartyId: Value(supplierPartyId.value),
          truckId: Value(truckId?.value),
          driverId: Value(driverId?.value),
          purchaseDate: Value(purchaseDate.toIsoDate()),
          purchasedWeightKg: Value(purchasedWeight.inKg),
          ratePaisaPerMt: Value(ratePaisaPerMt),
          totalAmountPaisa: Value(totalAmount.paisa),
          mineName: Value(mineName?.trim()),
        ),
      );
      await _queueDraft(dealId);
    });

    return DealPurchase(
      id: PurchaseId(existingRow.id),
      dealId: dealId,
      supplierPartyId: supplierPartyId,
      truckId: truckId,
      driverId: driverId,
      purchaseDate: purchaseDate,
      purchasedWeight: purchasedWeight,
      ratePaisaPerMt: ratePaisaPerMt,
      totalAmount: totalAmount,
      mineName: mineName?.trim(),
      status: 'draft',
      createdAt: existingRow.createdAt,
    );
  }

  /// Deletes a draft deal and its unposted draft purchase (CT-031).
  ///
  /// Invariants:
  /// - Strictly only permitted for deals in [DealStatus.draft].
  /// - Posted purchases or finalized sales cannot be deleted (throws [ValidationFailure]).
  /// - Guarantees zero ledger row deletions (drafts never posted).
  Future<void> deleteDraftDeal(DealId dealId) async {
    final deal = await getDealById(dealId);
    if (deal == null) {
      throw ValidationFailure(
        message: 'Deal with ID "$dealId" does not exist.',
      );
    }

    if (deal.status != DealStatus.draft) {
      throw const ValidationFailure(
        message: 'Cannot delete a confirmed or active deal. Posted deals are immutable; use reversals.',
      );
    }

    final purchaseRows = await (_db.select(
      _db.purchases,
    )..where((p) => p.dealId.equals(dealId.value))).get();
    for (final p in purchaseRows) {
      if (p.status != 'draft') {
        throw const ValidationFailure(
          message: 'Cannot delete a deal with a committed or posted purchase.',
        );
      }
    }

    final saleRows = await (_db.select(
      _db.sales,
    )..where((s) => s.dealId.equals(dealId.value))).get();
    if (saleRows.any((sale) => sale.status != 'draft')) {
      throw const ValidationFailure(
        message: 'Cannot delete a deal with a posted sale.',
      );
    }

    await _db.transaction(() async {
      await (_db.delete(
        _db.sales,
      )..where((s) => s.dealId.equals(dealId.value))).go();
      await (_db.delete(
        _db.purchases,
      )..where((p) => p.dealId.equals(dealId.value))).go();

      await (_db.delete(
        _db.deals,
      )..where((d) => d.id.equals(dealId.value))).go();
      await _mutable.queue(
        dealerId: dealerId,
        type: 'DRAFT_DEAL',
        id: dealId.value,
        record: const {},
        deleted: true,
      );
    });
  }

  /// Saves optional sale details with a draft purchase without posting finance.
  Future<DealSale> saveDraftSale({
    required DealId dealId,
    required PartyId customerPartyId,
    required BusinessDate saleDate,
    required WeightMt soldWeight,
    required int ratePaisaPerMt,
    required String mineNo,
  }) async {
    final aggregate = await getDealAggregate(dealId);
    if (aggregate == null ||
        !aggregate.deal.isDraft ||
        aggregate.purchase == null ||
        !aggregate.purchase!.isDraft) {
      throw const ValidationFailure(
        message: 'Sale details can only be edited while the deal is a draft.',
      );
    }
    if (mineNo.trim().isEmpty ||
        !soldWeight.isPositive ||
        ratePaisaPerMt <= 0) {
      throw const ValidationFailure(
        message: 'Customer sale requires Mine No., sold weight and sale rate.',
      );
    }
    if (aggregate.purchase!.supplierPartyId.value.toLowerCase() ==
        customerPartyId.value.toLowerCase()) {
      throw const ValidationFailure(
        message:
            'Customer and supplier must be different parties for this deal.',
      );
    }
    final customer = await (_db.select(
      _db.parties,
    )..where((p) => p.id.equals(customerPartyId.value))).getSingleOrNull();
    if (customer == null) {
      throw const ValidationFailure(
        message: 'Selected customer does not exist.',
      );
    }
    final existing = aggregate.sale;
    if (existing == null) {
      return recordSale(
        dealId: dealId,
        customerPartyId: customerPartyId,
        saleDate: saleDate,
        soldWeight: soldWeight,
        ratePaisaPerMt: ratePaisaPerMt,
        mineNo: mineNo,
        isFinalized: false,
      );
    }
    if (existing.isFinalized) {
      throw const ValidationFailure(
        message: 'A finalized sale cannot be edited.',
      );
    }
    final total = RatePerMt.fromPaisa(ratePaisaPerMt)
        .calculateTotal(soldWeight);
    await _db.transaction(() async {
      await (_db.update(
        _db.sales,
      )..where((s) => s.id.equals(existing.id.value))).write(
        SalesCompanion(
          customerPartyId: Value(customerPartyId.value),
          saleDate: Value(saleDate.toIsoDate()),
          soldWeightKg: Value(soldWeight.inKg),
          ratePaisaPerMt: Value(ratePaisaPerMt),
          totalAmountPaisa: Value(total.paisa),
          mineNo: Value(mineNo.trim()),
        ),
      );
      await _queueDraft(dealId);
    });
    return (await getDealAggregate(dealId))!.sale!;
  }

  Future<void> removeDraftSale(DealId dealId) async {
    final aggregate = await getDealAggregate(dealId);
    if (aggregate == null ||
        !aggregate.deal.isDraft ||
        (aggregate.sale != null && aggregate.sale!.status != 'draft')) {
      throw const ValidationFailure(
        message: 'Only an unposted draft sale can be removed.',
      );
    }
    await _db.transaction(() async {
      await (_db.delete(
        _db.sales,
      )..where((s) => s.dealId.equals(dealId.value))).go();
      await _queueDraft(dealId);
    });
  }

  /// Converts a valid draft purchase into a committed/posted purchase (CT-033).
  ///
  /// Invariants:
  /// - Exactly one purchase journal with equal debit (Virtual Inventory Asset)
  ///   and credit (Supplier Payable Liability).
  /// - Deal transitions from [DealStatus.draft] -> [DealStatus.pendingSale].
  /// - Purchase status transitions from 'draft' -> 'posted'.
  /// - Recognizes virtual inventory lot for the purchased MT weight and cost basis.
  /// - Retries with the same OperationId are idempotent / rejected by deduplication.
  /// - Outbox event written atomically within the SQLite transaction.
  Future<DealAggregate> confirmPurchasePosting({
    required DealId dealId,
    OperationId? operationId,
  }) async {
    final effectiveOperationId =
        operationId ?? uuidService.generateOperationId();

    // 1. Guard against duplicate command retry immediately (CT-033 / idempotency)
    await _unitOfWork.dedupService.ensureNotProcessed(effectiveOperationId);

    final aggregate = await getDealAggregate(dealId);
    if (aggregate == null) {
      throw ValidationFailure(
        message: 'Deal with ID "$dealId" does not exist.',
      );
    }

    if (aggregate.deal.status != DealStatus.draft) {
      throw ValidationFailure(
        message:
            'Cannot confirm purchase. Deal is already in "${aggregate.deal.status.name}" state.',
      );
    }

    final purchase = aggregate.purchase;
    if (purchase == null) {
      throw const ValidationFailure(
        message: 'Cannot confirm purchase. No purchase record has been created for this deal.',
      );
    }

    if (!purchase.isDraft) {
      throw const ValidationFailure(message: 'Purchase is already posted.');
    }

    if (!purchase.purchasedWeight.isPositive) {
      throw const ValidationFailure(
        message: 'Purchased weight must be greater than zero.',
      );
    }

    if (purchase.ratePaisaPerMt <= 0) {
      throw const ValidationFailure(
        message: 'Purchase rate must be greater than zero.',
      );
    }

    final rate = RatePerMt.fromPaisa(purchase.ratePaisaPerMt);

    // Build balanced double-entry journal draft
    final journal = JournalEntryDraft(
      memo: 'Purchase confirmation: ${aggregate.deal.dealNumber}',
      lines: [
        // Debit: Virtual Coal Inventory (Asset)
        JournalLineDraft.debit(
          accountType: AccountType.asset,
          amount: purchase.totalAmount,
          memo:
              'Virtual inventory: ${purchase.purchasedWeight.format()} @ ${rate.format()}',
        ),
        // Credit: Supplier Payable (Liability)
        JournalLineDraft.credit(
          partyId: purchase.supplierPartyId,
          accountType: AccountType.liability,
          amount: purchase.totalAmount,
          memo: 'Supplier payable: ${aggregate.deal.dealNumber}',
        ),
      ],
    );

    final inventoryLotId = uuidService.generate();
    await _unitOfWork.executeCommand(
      operationId: effectiveOperationId,
      aggregateType: 'deal',
      aggregateId: aggregate.deal.id.value,
      eventType: 'PURCHASE_CONFIRMED',
      accountingDate: purchase.purchaseDate,
      journalEntry: journal,
      dealerId: dealerId,
      payload: {
        'deal_id': aggregate.deal.id.value,
        'deal_number': aggregate.deal.dealNumber,
        'dealer_id': dealerId,
        'purchase_id': purchase.id.value,
        'inventory_lot_id': inventoryLotId,
        'supplier_party_id': purchase.supplierPartyId.value,
        'truck_id': purchase.truckId?.value,
        'driver_id': purchase.driverId?.value,
        'purchase_date': purchase.purchaseDate.toIsoDate(),
        'purchased_weight_kg': purchase.purchasedWeight.inKg,
        'rate_paisa_per_mt': purchase.ratePaisaPerMt,
        'total_amount_paisa': purchase.totalAmount.paisa,
        'mine_name': purchase.mineName,
      },
      action: (context) async {
        final now = DateTime.now();

        // 1. Update purchase status to posted
        await (context.db.update(
          context.db.purchases,
        )..where((p) => p.id.equals(purchase.id.value))).write(
          PurchasesCompanion(
            operationId: Value(effectiveOperationId.value.toLowerCase()),
            status: const Value('posted'),
          ),
        );

        // 2. Transition deal status to pending_sale
        await (context.db.update(
          context.db.deals,
        )..where((d) => d.id.equals(aggregate.deal.id.value))).write(
          DealsCompanion(
            status: Value(DealStatus.pendingSale.dbValue),
            updatedAt: Value(now),
          ),
        );

        // 3. Insert virtual inventory lot
        final lotId = inventoryLotId;
        await context.db
            .into(context.db.virtualInventoryLots)
            .insert(
              VirtualInventoryLotsCompanion.insert(
                id: lotId,
                dealId: aggregate.deal.id.value,
                weightKg: purchase.purchasedWeight.inKg,
                costBasisPaisa: purchase.totalAmount.paisa,
                isReleased: const Value(false),
                createdAt: now,
              ),
            );
      },
    );

    final updatedAggregate = await getDealAggregate(dealId);
    return updatedAggregate!;
  }

  /// Records a finalized sale linked to a deal.
  ///
  /// Invariants:
  /// - At most one active finalized sale per deal (DL-02).
  /// - One customer per deal; multi-customer split is strictly prohibited (DL-07).
  /// - Cannot attach a finalized sale to a Draft deal.
  Future<DealSale> recordSale({
    required DealId dealId,
    required PartyId customerPartyId,
    required BusinessDate saleDate,
    required WeightMt soldWeight,
    required int ratePaisaPerMt,
    String? mineNo,
    String paymentStatus = 'unpaid',
    bool isFinalized = true,
  }) async {
    final deal = await getDealById(dealId);
    if (deal == null) {
      throw ValidationFailure(
        message: 'Deal with ID "$dealId" does not exist.',
      );
    }

    // A draft sale is allowed, but it must remain unposted until purchase confirmation.
    if (deal.isDraft && isFinalized) {
      throw const ValidationFailure(
        message: 'Cannot record a sale against a Draft deal. Purchase must be committed first.',
      );
    }

    // Invariant: Existing purchase must be linked to deal
    final purchases = await (_db.select(
      _db.purchases,
    )..where((p) => p.dealId.equals(dealId.value))).get();
    if (purchases.isEmpty) {
      throw const ValidationFailure(
        message: 'Cannot record a sale for a deal without an active recorded purchase.',
      );
    }

    if (purchases.first.supplierPartyId.toLowerCase() ==
        customerPartyId.value.toLowerCase()) {
      throw const ValidationFailure(
        message:
            'Customer and supplier must be different parties for this deal.',
      );
    }

    // Verify customer party exists in master records
    final customerRows = await (_db.select(
      _db.parties,
    )..where((p) => p.id.equals(customerPartyId.value))).get();
    if (customerRows.isEmpty) {
      throw ValidationFailure(
        message:
            'Customer party "$customerPartyId" does not exist in master records.',
      );
    }

    if (!soldWeight.isPositive) {
      throw const ValidationFailure(
        message: 'Sold weight must be greater than zero.',
      );
    }
    if (ratePaisaPerMt <= 0) {
      throw const ValidationFailure(
        message: 'Sale rate must be greater than zero.',
      );
    }

    // Invariant: DL-07: No multi-customer split (at most one sale per deal)
    final existingSales = await (_db.select(
      _db.sales,
    )..where((s) => s.dealId.equals(dealId.value))).get();
    if (existingSales.any((sale) => sale.status != 'reversed')) {
      throw const ValidationFailure(
        message: 'A sale is already linked to this deal. Splitting a deal across multiple customers is strictly prohibited (DL-07).',
      );
    }

    final saleId = uuidService.generateSaleId();
    final rate = RatePerMt.fromPaisa(ratePaisaPerMt);
    final totalAmount = rate.calculateTotal(soldWeight);
    final status = isFinalized ? 'finalized' : 'draft';
    final now = DateTime.now();

    final sale = DealSale(
      id: saleId,
      dealId: dealId,
      customerPartyId: customerPartyId,
      saleDate: saleDate,
      soldWeight: soldWeight,
      ratePaisaPerMt: ratePaisaPerMt,
      totalAmount: totalAmount,
      mineNo: mineNo?.trim(),
      status: status,
      paymentStatus: paymentStatus,
      createdAt: now,
    );

    await _db.transaction(() async {
      await _db
          .into(_db.sales)
          .insert(
            SalesCompanion.insert(
              id: sale.id.value,
              dealId: sale.dealId.value,
              customerPartyId: sale.customerPartyId.value,
              saleDate: sale.saleDate.toIsoDate(),
              soldWeightKg: sale.soldWeight.inKg,
              ratePaisaPerMt: sale.ratePaisaPerMt,
              totalAmountPaisa: sale.totalAmount.paisa,
              mineNo: Value(sale.mineNo),
              status: sale.status,
              paymentStatus: sale.paymentStatus,
              createdAt: now,
            ),
          );
      if (!isFinalized && deal.status == DealStatus.draft) {
        await _queueDraft(dealId);
      }
    });

    return sale;
  }

  /// Converts a sale into a finalized, posted customer sale linked to a deal (CT-037).
  ///
  /// Invariants:
  /// - Deal must be in [DealStatus.pendingSale] state with an active committed purchase.
  /// - An unreleased virtual inventory lot must exist for this deal.
  /// - Strictly NO COGS recognized for unsold virtual inventory.
  /// - Exactly one active finalized sale per deal (DL-07: multi-customer split prohibited).
  /// - Balanced 4-line double-entry journal entry:
  ///   1. Debit Customer Receivable (Asset, partyId: customerPartyId, amount: sale.totalAmount)
  ///   2. Credit Sales Revenue (Revenue, amount: sale.totalAmount)
  ///   3. Debit Cost of Goods Sold (Expense, amount: lot.costBasisPaisa)
  ///   4. Credit Virtual Coal Inventory (Asset, amount: lot.costBasisPaisa)
  /// - Transitions deal status from [DealStatus.pendingSale] -> [DealStatus.completed] with closedAt set.
  /// - Virtual inventory lot is released (isReleased = true, releasedAt = now, cogsAmountPaisa = costBasisPaisa).
  /// - Deduplication ensures retries with same OperationId are rejected / idempotent.
  /// - Outbox event SALE_FINALIZED written atomically within the SQLite transaction.
  /// Finalizes customer sale against a committed purchase and virtual inventory lot (CT-037 / CT-038).
  ///
  /// Invariants (DL-06 / DL-07 / FN-04 / FN-05 / FN-06):
  /// - Exactly one active finalized sale per deal (DL-07).
  /// - Unsold coal remains virtual inventory; COGS recognized only upon sale finalization (DL-06).
  /// - Posts balanced double-entry journal (4 lines for sale + 2 lines for optional immediate receipt).
  ///   1. Debit Customer Receivable (Asset, partyId: customerPartyId, amount: sale.totalAmount)
  ///   2. Credit Sales Revenue (Revenue, amount: sale.totalAmount)
  ///   3. Debit Cost of Goods Sold (Expense, amount: lot.costBasisPaisa)
  ///   4. Credit Virtual Coal Inventory (Asset, amount: lot.costBasisPaisa)
  /// - Immediate receipt (CT-038 / FN-06):
  ///   - Optional one receiving owned bank/cash account.
  ///   - If amount == 0 or null -> paymentStatus is 'unpaid'.
  ///   - If amount > 0 and < total -> paymentStatus is 'partial'.
  ///   - If amount >= total -> paymentStatus is 'paid'.
  ///   - Sale + COGS + linked receipt are committed in ONE atomic transaction.
  ///   - Outbox events SALE_FINALIZED and PAYMENT_RECEIVED are generated with distinct deduplicated operation IDs.
  /// - Transitions deal status from [DealStatus.pendingSale] -> [DealStatus.completed] with closedAt set.
  /// - Virtual inventory lot is released (isReleased = true, releasedAt = now, cogsAmountPaisa = costBasisPaisa).
  /// - Deduplication ensures retries with same OperationId are rejected / idempotent.
  /// - Outbox event SALE_FINALIZED written atomically within the SQLite transaction.
  Future<DealAggregate> finalizeSalePosting({
    required DealId dealId,
    required PartyId customerPartyId,
    required BusinessDate saleDate,
    required WeightMt soldWeight,
    required int ratePaisaPerMt,
    String? mineNo,
    OperationId? operationId,
    AccountId? immediateReceiptAccountId,
    PkrAmount? immediateReceiptAmount,
    String? immediateReceiptNotes,
    OperationId? immediateReceiptOperationId,
  }) => _db.transaction(() async {
    final deliveryService = DeliveryService(db: _db, uuidService: uuidService);
    final existingDelivery = await deliveryService.getDeliveryForDeal(dealId);
    if (existingDelivery != null &&
        existingDelivery.deliveredWeight != soldWeight) {
      throw const ValidationFailure(
        message: 'Sale weight must match the already confirmed delivered weight. Correct the delivery through an auditable adjustment first.',
      );
    }
    if (existingDelivery != null &&
        (existingDelivery.status == DeliveryStatus.partial ||
            existingDelivery.status == DeliveryStatus.rejected)) {
      throw const ValidationFailure(
        message: 'A partial or rejected delivery cannot be finalized as a completed sale.',
      );
    }

    final aggregate = await _finalizeSalePostingCore(
      dealId: dealId,
      customerPartyId: customerPartyId,
      saleDate: saleDate,
      soldWeight: soldWeight,
      ratePaisaPerMt: ratePaisaPerMt,
      mineNo: mineNo,
      operationId: operationId,
      immediateReceiptAccountId: immediateReceiptAccountId,
      immediateReceiptAmount: immediateReceiptAmount,
      immediateReceiptNotes: immediateReceiptNotes,
      immediateReceiptOperationId: immediateReceiptOperationId,
    );
    final delivery =
        existingDelivery ??
        await deliveryService.confirmDelivery(
          draft: DeliveryDraft(
            dealId: dealId,
            deliveredWeight: soldWeight,
            deliveryDate: saleDate,
          ),
        );
    if (delivery.hasShortage && !delivery.isShortageApproved) {
      await deliveryService.approveShortage(
        deliveryId: delivery.id,
        reviewDate: saleDate,
        notes: 'Reviewed during sale finalization',
      );
    }
    return aggregate;
  });

  Future<DealAggregate> _finalizeSalePostingCore({
    required DealId dealId,
    required PartyId customerPartyId,
    required BusinessDate saleDate,
    required WeightMt soldWeight,
    required int ratePaisaPerMt,
    String? mineNo,
    OperationId? operationId,
    AccountId? immediateReceiptAccountId,
    PkrAmount? immediateReceiptAmount,
    String? immediateReceiptNotes,
    OperationId? immediateReceiptOperationId,
  }) async {
    final effectiveOperationId =
        operationId ?? uuidService.generateOperationId();

    // 1. Guard against duplicate command retry immediately (CT-037 / idempotency)
    await _unitOfWork.dedupService.ensureNotProcessed(effectiveOperationId);

    // Immediate receipt validation (CT-038)
    final hasImmediateReceipt =
        immediateReceiptAmount != null && immediateReceiptAmount.isPositive;
    if (immediateReceiptAmount != null && immediateReceiptAmount.isNegative) {
      throw const ValidationFailure(
        message: 'Immediate receipt amount cannot be negative.',
      );
    }
    if (hasImmediateReceipt && immediateReceiptAccountId == null) {
      throw const ValidationFailure(
        message: 'Receiving bank or cash account must be selected for immediate receipt.',
      );
    }

    final BankAccount? receivingAccount;
    final OperationId? effectiveReceiptOpId;
    if (hasImmediateReceipt) {
      final accountRows = await (_db.select(
        _db.bankAccounts,
      )..where((a) => a.id.equals(immediateReceiptAccountId!.value))).get();
      if (accountRows.isEmpty) {
        throw ValidationFailure(
          message:
              'Receiving account "$immediateReceiptAccountId" does not exist in master records.',
        );
      }
      receivingAccount = accountRows.first;
      effectiveReceiptOpId =
          immediateReceiptOperationId ?? uuidService.generateOperationId();
      await _unitOfWork.dedupService.ensureNotProcessed(effectiveReceiptOpId);
    } else {
      receivingAccount = null;
      effectiveReceiptOpId = null;
    }

    // 2. Fetch and validate Deal aggregate
    final aggregate = await getDealAggregate(dealId);
    if (aggregate == null) {
      throw ValidationFailure(
        message: 'Deal with ID "$dealId" does not exist.',
      );
    }

    if (aggregate.deal.isDraft) {
      throw const ValidationFailure(
        message: 'Cannot finalize sale on a Draft deal. Purchase must be committed first.',
      );
    }

    if (aggregate.deal.status != DealStatus.pendingSale) {
      throw ValidationFailure(
        message:
            'Cannot finalize sale. Deal is in "${aggregate.deal.status.name}" state.',
      );
    }

    final purchase = aggregate.purchase;
    if (purchase == null || purchase.isDraft) {
      throw const ValidationFailure(
        message: 'Cannot finalize sale without an active committed purchase.',
      );
    }

    if (purchase.supplierPartyId.value.toLowerCase() ==
        customerPartyId.value.toLowerCase()) {
      throw const ValidationFailure(
        message:
            'Customer and supplier must be different parties for this deal.',
      );
    }

    // 3. Verify customer party exists in master records
    final customerRows = await (_db.select(
      _db.parties,
    )..where((p) => p.id.equals(customerPartyId.value))).get();
    if (customerRows.isEmpty) {
      throw ValidationFailure(
        message:
            'Customer party "$customerPartyId" does not exist in master records.',
      );
    }

    // 4. Validate sold weight and rate
    if (!soldWeight.isPositive) {
      throw const ValidationFailure(
        message: 'Sold weight must be greater than zero.',
      );
    }
    if (ratePaisaPerMt <= 0) {
      throw const ValidationFailure(
        message: 'Sale rate must be greater than zero.',
      );
    }

    // 5. Invariant DL-07: At most one finalized sale per deal
    final existingSales = await (_db.select(
      _db.sales,
    )..where((s) => s.dealId.equals(dealId.value))).get();
    if (existingSales.any((s) => s.status == 'finalized')) {
      throw const ValidationFailure(
        message: 'A finalized sale has already been posted for this deal. Multiple sales are strictly prohibited (DL-07).',
      );
    }

    // 6. Enforce Virtual Inventory Lot exists and is unreleased (Strictly NO COGS for unsold inventory)
    final lots =
        await (_db.select(_db.virtualInventoryLots)..where(
              (l) => l.dealId.equals(dealId.value) & l.isReleased.equals(false),
            ))
            .get();
    if (lots.isEmpty) {
      throw const ValidationFailure(
        message: 'No active virtual inventory lot found for this deal. COGS cannot be recognized for unsold inventory.',
      );
    }
    final lot = lots.first;

    final rate = RatePerMt.fromPaisa(ratePaisaPerMt);
    final totalAmount = rate.calculateTotal(soldWeight);
    // A shortage approved before the sale already reduced inventory. Release
    // only the remaining cost; a shortage reviewed with this sale is instead
    // reclassified from COGS immediately after sale posting.
    final approvedDelivery =
        await (_db.select(_db.deliveries)..where(
              (d) =>
                  d.dealId.equals(dealId.value) &
                  d.status.equals(DeliveryStatus.shortageApproved.dbValue),
            ))
            .getSingleOrNull();
    final priorShortageCostPaisa = approvedDelivery == null
        ? 0
        : (approvedDelivery.shortageKg * purchase.ratePaisaPerMt / 1000)
              .round();
    if (priorShortageCostPaisa > lot.costBasisPaisa) {
      throw const ValidationFailure(
        message:
            'Approved shortage exceeds the available inventory cost basis.',
      );
    }
    final cogsAmount = PkrAmount.fromPaisa(
      lot.costBasisPaisa - priorShortageCostPaisa,
    );

    final String paymentStatus;
    if (!hasImmediateReceipt) {
      paymentStatus = 'unpaid';
    } else if (immediateReceiptAmount >= totalAmount) {
      paymentStatus = 'paid';
    } else {
      paymentStatus = 'partial';
    }

    // 7. Construct balanced double-entry journal draft (4 lines)
    final journal = JournalEntryDraft(
      memo: 'Sale finalization: ${aggregate.deal.dealNumber}',
      lines: [
        // Debit: Customer Receivable (Asset) -> Party signed balance effect: +totalAmount
        JournalLineDraft.debit(
          partyId: customerPartyId,
          accountType: AccountType.asset,
          amount: totalAmount,
          memo: 'Customer receivable: ${aggregate.deal.dealNumber}',
        ),
        // Credit: Sales Revenue (Revenue)
        JournalLineDraft.credit(
          accountType: AccountType.revenue,
          amount: totalAmount,
          memo:
              'Sales revenue: ${aggregate.deal.dealNumber} (${soldWeight.format()} @ ${rate.format()})',
        ),
        // Debit: Cost of Goods Sold (Expense)
        JournalLineDraft.debit(
          accountType: AccountType.expense,
          amount: cogsAmount,
          memo: 'COGS release for deal: ${aggregate.deal.dealNumber}',
        ),
        // Credit: Virtual Coal Inventory (Asset)
        JournalLineDraft.credit(
          accountType: AccountType.asset,
          amount: cogsAmount,
          memo: 'Virtual inventory release: ${aggregate.deal.dealNumber}',
        ),
      ],
    );

    final drafts = existingSales
        .where((sale) => sale.status == 'draft')
        .toList();
    if (drafts.length > 1) {
      throw const ValidationFailure(
        message: 'More than one draft sale exists for this deal.',
      );
    }
    final saleId = drafts.isNotEmpty
        ? SaleId(drafts.single.id)
        : uuidService.generateSaleId();

    // A new sale must not reach the cloud ahead of the previous cancellation.
    final previousReversalIds = <String>[];
    for (final prior in existingSales.where(
      (sale) => sale.status == 'reversed',
    )) {
      final original =
          await (_db.select(_db.journalEntries)..where(
                (row) => row.operationId.equals(prior.operationId ?? ''),
              ))
              .getSingleOrNull();
      if (original == null) {
        throw const ValidationFailure(
          message:
              'A cancelled sale is missing its original accounting record.',
        );
      }
      final reversal =
          await (_db.select(_db.journalEntries)
                ..where((row) => row.reversalOfEntryId.equals(original.id)))
              .getSingleOrNull();
      if (reversal == null) {
        throw const ValidationFailure(
          message: 'A cancelled sale is missing its reversal record.',
        );
      }
      previousReversalIds.add(reversal.operationId);
    }

    // 8. Execute atomically under SQLite transaction via UnitOfWork
    await _unitOfWork.executeCommand(
      operationId: effectiveOperationId,
      aggregateType: 'deal',
      aggregateId: aggregate.deal.id.value,
      eventType: 'SALE_FINALIZED',
      accountingDate: saleDate,
      journalEntry: journal,
      dealerId: dealerId,
      payload: {
        'deal_id': aggregate.deal.id.value,
        'deal_number': aggregate.deal.dealNumber,
        'dealer_id': dealerId,
        'sale_id': saleId.value,
        if (previousReversalIds.isNotEmpty)
          'prior_sale_reversal_operation_ids': previousReversalIds,
        'customer_party_id': customerPartyId.value,
        'sale_date': saleDate.toIsoDate(),
        'sold_weight_kg': soldWeight.inKg,
        'rate_paisa_per_mt': ratePaisaPerMt,
        'total_amount_paisa': totalAmount.paisa,
        'cogs_amount_paisa': cogsAmount.paisa,
        'mine_no': mineNo?.trim(),
        'payment_status': paymentStatus,
        if (hasImmediateReceipt) ...{
          'immediate_receipt_account_id': immediateReceiptAccountId!.value,
          'immediate_receipt_amount_paisa': immediateReceiptAmount.paisa,
        },
      },
      action: (context) async {
        final now = DateTime.now();

        // Step A: Insert or update sale record to 'finalized'
        if (drafts.isEmpty) {
          await context.db
              .into(context.db.sales)
              .insert(
                SalesCompanion.insert(
                  id: saleId.value,
                  operationId: Value(effectiveOperationId.value.toLowerCase()),
                  dealId: aggregate.deal.id.value,
                  customerPartyId: customerPartyId.value,
                  saleDate: saleDate.toIsoDate(),
                  soldWeightKg: soldWeight.inKg,
                  ratePaisaPerMt: ratePaisaPerMt,
                  totalAmountPaisa: totalAmount.paisa,
                  mineNo: Value(mineNo?.trim()),
                  status: 'finalized',
                  paymentStatus: paymentStatus,
                  createdAt: now,
                ),
              );
        } else {
          await (context.db.update(
            context.db.sales,
          )..where((s) => s.id.equals(saleId.value))).write(
            SalesCompanion(
              operationId: Value(effectiveOperationId.value.toLowerCase()),
              customerPartyId: Value(customerPartyId.value),
              saleDate: Value(saleDate.toIsoDate()),
              soldWeightKg: Value(soldWeight.inKg),
              ratePaisaPerMt: Value(ratePaisaPerMt),
              totalAmountPaisa: Value(totalAmount.paisa),
              mineNo: Value(mineNo?.trim()),
              status: const Value('finalized'),
              paymentStatus: Value(paymentStatus),
            ),
          );
        }

        // Step B: Transition deal status to completed with closedAt
        await (context.db.update(
          context.db.deals,
        )..where((d) => d.id.equals(aggregate.deal.id.value))).write(
          DealsCompanion(
            status: Value(DealStatus.completed.dbValue),
            updatedAt: Value(now),
            closedAt: Value(now),
          ),
        );

        // Step C: Mark virtual inventory lot as released with remaining COGS.
        await (context.db.update(
          context.db.virtualInventoryLots,
        )..where((l) => l.id.equals(lot.id))).write(
          VirtualInventoryLotsCompanion(
            isReleased: const Value(true),
            releasedAt: Value(now),
            cogsAmountPaisa: Value(cogsAmount.paisa),
          ),
        );

        // Step D: If immediate receipt recorded, atomically insert voucher, receipt journal, outbox, and dedup (CT-038)
        if (hasImmediateReceipt &&
            receivingAccount != null &&
            effectiveReceiptOpId != null) {
          final receiptOpId = effectiveReceiptOpId;
          final recAccount = receivingAccount;
          final receiptVoucherId = uuidService.generateVoucherId();

          // 1. Payment voucher row
          await context.db
              .into(context.db.paymentVouchers)
              .insert(
                PaymentVouchersCompanion.insert(
                  id: receiptVoucherId.value.toLowerCase(),
                  operationId: receiptOpId.value.toLowerCase(),
                  dealerId: recAccount.dealerId,
                  voucherType: 'party_receipt_received',
                  accountId: immediateReceiptAccountId!.value.toLowerCase(),
                  destinationAccountId: const Value(null),
                  partyId: Value(customerPartyId.value.toLowerCase()),
                  dealId: Value(aggregate.deal.id.value.toLowerCase()),
                  amountPaisa: immediateReceiptAmount.paisa,
                  paymentDate: saleDate.toIsoDate(),
                  notes: Value(immediateReceiptNotes?.trim()),
                  isReversed: const Value(false),
                  createdAt: now,
                ),
              );

          // 2. Receipt Journal Entry
          final receiptJournalId = uuidService.generate();
          await context.db
              .into(context.db.journalEntries)
              .insert(
                JournalEntriesCompanion.insert(
                  id: receiptJournalId,
                  operationId: receiptOpId.value.toLowerCase(),
                  accountingDate: saleDate.toIsoDate(),
                  memo: Value(
                    'Immediate receipt: ${aggregate.deal.dealNumber}',
                  ),
                  createdAt: now,
                ),
              );

          // 3. Receipt Journal Line: Dr. Receiving Account (Asset +)
          await context.db
              .into(context.db.journalLines)
              .insert(
                JournalLinesCompanion.insert(
                  id: uuidService.generate(),
                  entryId: receiptJournalId,
                  accountId: Value(
                    immediateReceiptAccountId.value.toLowerCase(),
                  ),
                  accountType: AccountType.asset.name,
                  debitPaisa: Value(immediateReceiptAmount.paisa),
                  creditPaisa: const Value(0),
                  memo: Value(
                    'Immediate receipt into ${recAccount.accountLabel}',
                  ),
                ),
              );

          // 4. Receipt Journal Line: Cr. Customer Party (Asset - / Receivable -)
          await context.db
              .into(context.db.journalLines)
              .insert(
                JournalLinesCompanion.insert(
                  id: uuidService.generate(),
                  entryId: receiptJournalId,
                  partyId: Value(customerPartyId.value.toLowerCase()),
                  accountType: AccountType.asset.name,
                  debitPaisa: const Value(0),
                  creditPaisa: Value(immediateReceiptAmount.paisa),
                  memo: Value(
                    'Immediate customer payment (${aggregate.deal.dealNumber})',
                  ),
                ),
              );

          // 5. Outbox Event (CT-078 / Architecture §7)
          final receiptPayload = {
            'voucher_id': receiptVoucherId.value,
            'voucher_type': 'party_receipt_received',
            'account_id': immediateReceiptAccountId.value,
            'party_id': customerPartyId.value,
            'deal_id': aggregate.deal.id.value,
            'amount_paisa': immediateReceiptAmount.paisa,
            'payment_date': saleDate.toIsoDate(),
            'notes': immediateReceiptNotes?.trim(),
            'dealer_id': recAccount.dealerId,
          };
          final receiptPayloadJson = jsonEncode(receiptPayload);
          final receiptPayloadHash = computePayloadHash(receiptPayload);

          await context.db
              .into(context.db.syncOutbox)
              .insert(
                SyncOutboxCompanion.insert(
                  id: uuidService.generate(),
                  operationId: receiptOpId.value.toLowerCase(),
                  aggregateType: 'payment_voucher',
                  aggregateId: receiptVoucherId.value,
                  eventType: 'PAYMENT_RECEIVED',
                  payloadJson: receiptPayloadJson,
                  payloadHash: Value(receiptPayloadHash),
                  dealerId: Value(recAccount.dealerId),
                  status: const Value('pending'),
                  createdAt: now,
                ),
              );

          // 6. Inbox Dedup Record
          await context.db
              .into(context.db.inboxDedup)
              .insert(
                InboxDedupCompanion.insert(
                  operationId: receiptOpId.value.toLowerCase(),
                  processedAt: now,
                ),
              );
        }
      },
    );

    final updatedAggregate = await getDealAggregate(dealId);
    return updatedAggregate!;
  }

  /// Streams deals, optionally filtered by status, search query, and date range (CT-034).
  Future<void> _queueDraft(DealId id) async {
    final deal = await (_db.select(
      _db.deals,
    )..where((d) => d.id.equals(id.value))).getSingle();
    final purchase = await (_db.select(
      _db.purchases,
    )..where((p) => p.dealId.equals(id.value))).getSingleOrNull();
    final sale = await (_db.select(
      _db.sales,
    )..where((s) => s.dealId.equals(id.value))).getSingleOrNull();
    await _mutable.queue(
      dealerId: dealerId,
      type: 'DRAFT_DEAL',
      id: id.value,
      record: {
        'deal': deal.toJson(),
        'purchase': purchase?.toJson(),
        'sale': sale?.toJson(),
      },
    );
  }

  /// Enqueue the current unposted aggregate after another draft-only service
  /// changes a child field inside the same local transaction.
  Future<void> queueDraftSnapshot(DealId id) async => _queueDraft(id);

  Stream<List<Deal>> watchDeals({
    DealStatus? filterStatus,
    String? searchQuery,
    BusinessDate? fromDate,
    BusinessDate? toDate,
  }) {
    final supplierParties = _db.alias(_db.parties, 'sp');
    final customerParties = _db.alias(_db.parties, 'cp');

    final query = _db.select(_db.deals).join([
      leftOuterJoin(
        _db.purchases,
        _db.purchases.dealId.equalsExp(_db.deals.id),
      ),
      leftOuterJoin(
        supplierParties,
        supplierParties.id.equalsExp(_db.purchases.supplierPartyId),
      ),
      leftOuterJoin(_db.trucks, _db.trucks.id.equalsExp(_db.purchases.truckId)),
      leftOuterJoin(
        _db.drivers,
        _db.drivers.id.equalsExp(_db.purchases.driverId),
      ),
      leftOuterJoin(
        _db.sales,
        _db.sales.dealId.equalsExp(_db.deals.id) &
            _db.sales.status.equals('finalized'),
      ),
      leftOuterJoin(
        customerParties,
        customerParties.id.equalsExp(_db.sales.customerPartyId),
      ),
    ])..orderBy([OrderingTerm.desc(_db.deals.createdAt)]);

    if (filterStatus != null) {
      query.where(_db.deals.status.equals(filterStatus.dbValue));
    }

    if (fromDate != null) {
      query.where(
        _db.purchases.purchaseDate.isBiggerOrEqualValue(fromDate.toIsoDate()),
      );
    }
    if (toDate != null) {
      query.where(
        _db.purchases.purchaseDate.isSmallerOrEqualValue(toDate.toIsoDate()),
      );
    }

    return query.watch().map((rows) {
      final list = rows.map((row) {
        final dealRow = row.readTable(_db.deals);
        final purchaseRow = row.readTableOrNull(_db.purchases);
        final supplierRow = row.readTableOrNull(supplierParties);
        final truckRow = row.readTableOrNull(_db.trucks);
        final driverRow = row.readTableOrNull(_db.drivers);
        final saleRow = row.readTableOrNull(_db.sales);
        final customerRow = row.readTableOrNull(customerParties);

        return Deal(
          id: DealId(dealRow.id),
          dealerId: dealRow.dealerId,
          dealNumber: dealRow.dealNumber,
          devicePrefix: dealRow.devicePrefix,
          localSequence: dealRow.localSequence,
          status: DealStatus.fromDbValue(dealRow.status),
          isReversed: dealRow.isReversed,
          reversalReason: dealRow.reversalReason,
          reversalDealId: dealRow.reversalDealId != null
              ? DealId(dealRow.reversalDealId!)
              : null,
          createdAt: dealRow.createdAt,
          updatedAt: dealRow.updatedAt,
          closedAt: dealRow.closedAt,
          purchaseDate: purchaseRow != null
              ? BusinessDate.parse(purchaseRow.purchaseDate)
              : null,
          supplierName: supplierRow?.name,
          purchasedWeight: purchaseRow != null
              ? WeightMt.fromKg(purchaseRow.purchasedWeightKg)
              : null,
          purchaseTotal: purchaseRow != null
              ? PkrAmount.fromPaisa(purchaseRow.totalAmountPaisa)
              : null,
          customerName: customerRow?.name,
          soldWeight: saleRow != null
              ? WeightMt.fromKg(saleRow.soldWeightKg)
              : null,
          saleTotal: saleRow != null
              ? PkrAmount.fromPaisa(saleRow.totalAmountPaisa)
              : null,
          purchaseRatePaisaPerMt: purchaseRow?.ratePaisaPerMt,
          truckPlate: truckRow?.plateNumber,
          driverName: driverRow?.name,
          mineName: purchaseRow?.mineName,
        );
      }).toList();

      if (searchQuery != null && searchQuery.trim().isNotEmpty) {
        final q = searchQuery.trim().toLowerCase();
        return list.where((d) {
          final matchNum = d.dealNumber.toLowerCase().contains(q);
          final matchSup = d.supplierName?.toLowerCase().contains(q) ?? false;
          final matchCust = d.customerName?.toLowerCase().contains(q) ?? false;
          final matchTruck = d.truckPlate?.toLowerCase().contains(q) ?? false;
          final matchMine = d.mineName?.toLowerCase().contains(q) ?? false;
          return matchNum || matchSup || matchCust || matchTruck || matchMine;
        }).toList();
      }

      return list;
    });
  }

  /// Streams deals currently pending sale finalization.
  Stream<List<Deal>> watchPendingSales() {
    return watchDeals(filterStatus: DealStatus.pendingSale);
  }

  Deal _mapDeal(dynamic row) {
    return Deal(
      id: DealId(row.id as String),
      dealerId: row.dealerId as String,
      dealNumber: row.dealNumber as String,
      devicePrefix: row.devicePrefix as String,
      localSequence: row.localSequence as int,
      status: DealStatus.fromDbValue(row.status as String),
      isReversed: row.isReversed as bool,
      reversalReason: row.reversalReason as String?,
      reversalDealId: row.reversalDealId != null
          ? DealId(row.reversalDealId as String)
          : null,
      createdAt: row.createdAt as DateTime,
      updatedAt: row.updatedAt as DateTime,
      closedAt: row.closedAt as DateTime?,
    );
  }

  DealPurchase _mapPurchase(dynamic row) {
    return DealPurchase(
      id: PurchaseId(row.id as String),
      dealId: DealId(row.dealId as String),
      operationId: row.operationId as String?,
      supplierPartyId: PartyId(row.supplierPartyId as String),
      truckId: row.truckId != null ? TruckId(row.truckId as String) : null,
      driverId: row.driverId != null ? DriverId(row.driverId as String) : null,
      purchaseDate: BusinessDate.parse(row.purchaseDate as String),
      purchasedWeight: WeightMt.fromKg(row.purchasedWeightKg as int),
      ratePaisaPerMt: row.ratePaisaPerMt as int,
      totalAmount: PkrAmount.fromPaisa(row.totalAmountPaisa as int),
      mineName: row.mineName as String?,
      status: row.status as String,
      createdAt: row.createdAt as DateTime,
    );
  }

  DealSale _mapSale(dynamic row) {
    return DealSale(
      id: SaleId(row.id as String),
      dealId: DealId(row.dealId as String),
      operationId: row.operationId as String?,
      customerPartyId: PartyId(row.customerPartyId as String),
      saleDate: BusinessDate.parse(row.saleDate as String),
      soldWeight: WeightMt.fromKg(row.soldWeightKg as int),
      ratePaisaPerMt: row.ratePaisaPerMt as int,
      totalAmount: PkrAmount.fromPaisa(row.totalAmountPaisa as int),
      mineNo: row.mineNo as String?,
      status: row.status as String,
      paymentStatus: row.paymentStatus as String,
      createdAt: row.createdAt as DateTime,
    );
  }
}
