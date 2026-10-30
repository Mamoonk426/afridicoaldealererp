import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/identity/identifiers.dart';
import '../models/delivery_record.dart';
import '../services/delivery_service.dart';

export '../models/delivery_draft.dart';
export '../models/delivery_record.dart';
export '../models/delivery_status.dart';
export '../services/delivery_service.dart';

/// Provider for DeliveryService instance.
final deliveryServiceProvider = Provider<DeliveryService>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return DeliveryService(db: db);
});

/// Stream of delivery record for a specific deal.
final deliveryForDealStreamProvider =
    StreamProvider.family<DeliveryRecord?, DealId>((ref, dealId) {
      final service = ref.watch(deliveryServiceProvider);
      return service.watchDeliveryForDeal(dealId);
    });

/// Stream of all delivery records across deals.
final allDeliveriesStreamProvider = StreamProvider<List<DeliveryRecord>>((ref) {
  final service = ref.watch(deliveryServiceProvider);
  return service.watchAllDeliveries();
});
