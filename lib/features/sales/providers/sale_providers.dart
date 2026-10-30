import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/sale_calculation_service.dart';

export '../services/sale_calculation_service.dart';

/// Provider for [SaleCalculationService].
final saleCalculationServiceProvider = Provider<SaleCalculationService>((ref) {
  return const SaleCalculationService();
});
