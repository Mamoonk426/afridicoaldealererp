import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/unit_of_work.dart';
import '../../../core/identity/identity_providers.dart';
import '../models/weighment_record.dart';
import '../services/weighbridge_service.dart';

export '../models/weighment_draft.dart';
export '../models/weighment_record.dart';
export '../services/weighbridge_service.dart';

/// Provider for [WeighbridgeService].
final weighbridgeServiceProvider = Provider<WeighbridgeService>((ref) {
  final db = ref.watch(appDatabaseProvider);
  final unitOfWork = ref.watch(unitOfWorkProvider);
  final uuidService = ref.watch(uuidServiceProvider);

  return WeighbridgeService(
    db: db,
    unitOfWork: unitOfWork,
    uuidService: uuidService,
  );
});

/// Stream provider for all recorded weighments across all deals.
final allWeighmentsProvider = StreamProvider<List<WeighmentRecord>>((ref) {
  final service = ref.watch(weighbridgeServiceProvider);
  return service.watchAllWeighments();
});

/// Stream provider for weighments linked to a specific deal.
final weighmentsForDealProvider =
    StreamProvider.family<List<WeighmentRecord>, DealId>((ref, dealId) {
      final service = ref.watch(weighbridgeServiceProvider);
      return service.watchWeighmentsForDeal(dealId);
    });
