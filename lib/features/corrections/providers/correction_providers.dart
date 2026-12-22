import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/accounting/financial_reversal_providers.dart';
import '../../../core/database/app_database.dart';
import '../../../core/identity/identity_providers.dart';
import '../../deals/providers/deal_providers.dart';
import '../../deliveries/providers/delivery_providers.dart';
import '../../expenses/providers/expense_providers.dart';
import '../../payments/providers/payment_providers.dart';
import '../models/transaction_correction.dart';
import '../services/transaction_correction_service.dart';

export '../models/transaction_correction.dart';
export '../services/transaction_correction_service.dart';

final transactionCorrectionServiceProvider =
    Provider<TransactionCorrectionService>((ref) {
      return TransactionCorrectionService(
        ref.watch(appDatabaseProvider),
        ref.watch(financialReversalServiceProvider),
        ref.watch(dealServiceProvider),
        ref.watch(paymentServiceProvider),
        ref.watch(expenseServiceProvider),
        ref.watch(deliveryServiceProvider),
        ref.watch(uuidServiceProvider),
      );
    });

final correctionHistoryStreamProvider =
    StreamProvider<List<TransactionCorrectionRecord>>((ref) {
      return ref
          .watch(transactionCorrectionServiceProvider)
          .watchCorrectionHistory();
    });

final dealCorrectionHistoryStreamProvider =
    StreamProvider.family<List<TransactionCorrectionRecord>, DealId>((
      ref,
      dealId,
    ) {
      return ref
          .watch(transactionCorrectionServiceProvider)
          .watchDealCorrectionHistory(dealId);
    });

final correctionSyncInfoProvider = FutureProvider.autoDispose
    .family<TransactionCorrectionSyncInfo, String>((ref, operationId) {
      return ref
          .watch(transactionCorrectionServiceProvider)
          .getSyncInfo(operationId);
    });

/// Original posted transaction values for prefilling a replacement form.
final correctionSourceProvider = FutureProvider.autoDispose
    .family<CorrectionSource?, String>((ref, originalOperationId) {
      return ref
          .watch(transactionCorrectionServiceProvider)
          .loadCorrectionSourceForOperation(originalOperationId);
    });

final purchaseCorrectionSourceForDealProvider = FutureProvider.autoDispose
    .family<PurchaseCorrectionSource?, DealId>((ref, dealId) {
      return ref
          .watch(transactionCorrectionServiceProvider)
          .loadPurchaseCorrectionSourceForDeal(dealId);
    });

final saleCorrectionSourceForDealProvider = FutureProvider.autoDispose
    .family<SaleCorrectionSource?, DealId>((ref, dealId) {
      return ref
          .watch(transactionCorrectionServiceProvider)
          .loadSaleCorrectionSourceForDeal(dealId);
    });
