import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart' hide Deal;
import '../../../core/database/unit_of_work.dart';
import '../../../core/identity/identity_providers.dart';
import '../../../core/supabase_client/providers/supabase_providers.dart';
import '../models/deal.dart';
import '../models/deal_aggregate.dart';
import '../services/deal_service.dart';

export '../models/deal.dart';
export '../models/deal_aggregate.dart';
export '../models/deal_purchase.dart';
export '../models/deal_sale.dart';
export '../models/deal_status.dart';
export '../models/deal_financial_breakdown.dart';
export '../services/deal_service.dart';

/// Provider for [DealService].
final dealServiceProvider = Provider<DealService>((ref) {
  final db = ref.watch(appDatabaseProvider);
  final uuidService = ref.watch(uuidServiceProvider);
  final deviceEnrollmentService = ref.watch(deviceEnrollmentServiceProvider);
  final unitOfWork = ref.watch(unitOfWorkProvider);
  final supabase = ref.watch(supabaseClientProvider);
  return DealService(
    database: db,
    uuidService: uuidService,
    deviceEnrollmentService: deviceEnrollmentService,
    unitOfWork: unitOfWork,
    supabaseClient: supabase,
  );
});

/// Stream provider for all deals ordered by creation date descending.
final dealsStreamProvider = StreamProvider<List<Deal>>((ref) {
  final service = ref.watch(dealServiceProvider);
  return service.watchDeals();
});

/// Stream provider for deals in pending_sale state awaiting customer sale finalization.
final pendingSalesStreamProvider = StreamProvider<List<Deal>>((ref) {
  final service = ref.watch(dealServiceProvider);
  return service.watchPendingSales();
});

/// Family provider for fetching a full [DealAggregate] by [DealId].
final dealAggregateProvider = FutureProvider.family<DealAggregate?, DealId>((
  ref,
  dealId,
) {
  final service = ref.watch(dealServiceProvider);
  return service.getDealAggregate(dealId);
});

/// Family stream provider for watching a full [DealAggregate] by [DealId].
final dealAggregateStreamProvider =
    StreamProvider.family<DealAggregate?, DealId>((ref, dealId) {
      final service = ref.watch(dealServiceProvider);
      return service.watchDealAggregate(dealId);
    });

/// Maps each dealId to its active purchase's supplier [PartyId].
final dealSupplierMapProvider = FutureProvider<Map<DealId, PartyId>>((ref) async {
  await ref.watch(dealsStreamProvider.future);
  final db = ref.watch(appDatabaseProvider);
  final rows = await db.select(db.purchases).get();
  return {
    for (final p in rows)
      if (p.status != 'reversed')
        DealId(p.dealId): PartyId(p.supplierPartyId),
  };
});
