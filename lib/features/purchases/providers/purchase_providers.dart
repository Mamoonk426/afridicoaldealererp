import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../deals/providers/deal_providers.dart';
import '../../expenses/providers/expense_providers.dart';
import '../services/purchase_calculation_service.dart';
import '../services/purchase_expense_flow_service.dart';

export '../services/purchase_calculation_service.dart';

/// Provider for [PurchaseCalculationService].
final purchaseCalculationServiceProvider = Provider<PurchaseCalculationService>(
  (ref) {
    return const PurchaseCalculationService();
  },
);

final purchaseExpenseFlowServiceProvider = Provider<PurchaseExpenseFlowService>(
  (ref) => PurchaseExpenseFlowService(
    db: ref.watch(appDatabaseProvider),
    dealService: ref.watch(dealServiceProvider),
    expenseService: ref.watch(expenseServiceProvider),
  ),
);
