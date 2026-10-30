import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/purchase_calculation_service.dart';

export '../services/purchase_calculation_service.dart';

/// Provider for [PurchaseCalculationService].
final purchaseCalculationServiceProvider = Provider<PurchaseCalculationService>(
  (ref) {
    return const PurchaseCalculationService();
  },
);
