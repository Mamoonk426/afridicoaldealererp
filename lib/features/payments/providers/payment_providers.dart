import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/accounting/projections_providers.dart';
import '../../../core/database/app_database.dart' hide PaymentVoucher;
import '../../../core/database/unit_of_work.dart';
import '../../../core/identity/identity_providers.dart';
import '../../deals/providers/deal_providers.dart';
import '../models/make_payment_draft.dart';
import '../models/payment_voucher.dart';
import '../models/receive_payment_draft.dart';
import '../services/payment_service.dart';

export '../models/make_payment_draft.dart';
export '../models/payment_voucher.dart';
export '../models/payment_voucher_type.dart';
export '../models/receive_payment_draft.dart';
export '../services/payment_service.dart';

/// Provider for [PaymentService].
final paymentServiceProvider = Provider<PaymentService>((ref) {
  final db = ref.watch(appDatabaseProvider);
  final uow = ref.watch(unitOfWorkProvider);
  final uuid = ref.watch(uuidServiceProvider);
  final projections = ref.watch(projectionsServiceProvider);
  return PaymentService(
    db: db,
    unitOfWork: uow,
    uuidService: uuid,
    projectionsService: projections,
  );
});

/// Streams all payment vouchers.
final paymentVouchersStreamProvider = StreamProvider<List<PaymentVoucher>>((
  ref,
) {
  final service = ref.watch(paymentServiceProvider);
  return service.watchVouchers();
});

/// Streams payment vouchers for a specific party.
final partyVouchersStreamProvider =
    StreamProvider.family<List<PaymentVoucher>, PartyId>((ref, partyId) {
      final service = ref.watch(paymentServiceProvider);
      return service.watchVouchersForParty(partyId);
    });

/// Streams payment vouchers explicitly linked to a deal.
final dealVouchersStreamProvider =
    StreamProvider.family<List<PaymentVoucher>, DealId>((ref, dealId) {
      final service = ref.watch(paymentServiceProvider);
      return service.watchVouchersForDeal(dealId);
    });

/// Async controller managing the receive payment voucher workflow (CT-044).
class ReceivePaymentController extends AutoDisposeAsyncNotifier<void> {
  @override
  Future<void> build() async {}

  Future<PaymentVoucher> submitReceivePayment(ReceivePaymentDraft draft) async {
    state = const AsyncValue.loading();
    try {
      final service = ref.read(paymentServiceProvider);
      final voucher = await service.postReceivePaymentVoucher(draft: draft);
      state = const AsyncValue.data(null);
      // Invalidate relevant projections
      ref.invalidate(partyBalanceProvider(draft.partyId));
      ref.invalidate(accountBalanceProvider(draft.accountId));
      if (draft.dealId != null) {
        ref.invalidate(dealAggregateStreamProvider(draft.dealId!));
      }
      return voucher;
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      rethrow;
    }
  }
}

/// Provider for [ReceivePaymentController].
final receivePaymentControllerProvider =
    AutoDisposeAsyncNotifierProvider<ReceivePaymentController, void>(
      ReceivePaymentController.new,
    );

/// Async controller managing the make payment voucher workflow (CT-045).
class MakePaymentController extends AutoDisposeAsyncNotifier<void> {
  @override
  Future<void> build() async {}

  Future<PaymentVoucher> submitMakePayment(MakePaymentDraft draft) async {
    state = const AsyncValue.loading();
    try {
      final service = ref.read(paymentServiceProvider);
      final voucher = await service.postMakePaymentVoucher(draft: draft);
      state = const AsyncValue.data(null);
      // Invalidate relevant projections
      ref.invalidate(partyBalanceProvider(draft.partyId));
      ref.invalidate(accountBalanceProvider(draft.accountId));
      if (draft.dealId != null) {
        ref.invalidate(dealAggregateStreamProvider(draft.dealId!));
      }
      return voucher;
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      rethrow;
    }
  }
}

/// Provider for [MakePaymentController].
final makePaymentControllerProvider =
    AutoDisposeAsyncNotifierProvider<MakePaymentController, void>(
      MakePaymentController.new,
    );
