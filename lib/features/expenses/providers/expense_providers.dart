import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/accounting/projections_providers.dart';
import '../../../core/database/app_database.dart'
    hide ExpenseVoucher, ExpenseLine;
import '../../../core/database/unit_of_work.dart';
import '../../../core/identity/identity_providers.dart';
import '../../../core/types/pkr_amount.dart';
import '../models/expense_voucher.dart';
import '../services/expense_service.dart';

export '../models/expense_category.dart';
export '../models/expense_line_draft.dart';
export '../models/expense_voucher.dart';
export '../models/expense_voucher_draft.dart';
export '../models/freight_payment_draft.dart';
export '../services/expense_service.dart';

/// Provider for the [ExpenseService] domain service.
final expenseServiceProvider = Provider<ExpenseService>((ref) {
  final db = ref.watch(appDatabaseProvider);
  final uuid = ref.watch(uuidServiceProvider);
  return ExpenseService(
    db: db,
    unitOfWork: UnitOfWork(db: db, uuidService: uuid),
    uuidService: uuid,
    projectionsService: ref.watch(projectionsServiceProvider),
  );
});

/// Streams itemized direct expense lines for a specific deal (CT-051).
final dealDirectExpensesStreamProvider =
    StreamProvider.family<List<ExpenseLine>, DealId>((ref, dealId) {
      final service = ref.watch(expenseServiceProvider);
      return service.watchDirectExpensesForDeal(dealId);
    });

/// Enriches itemized direct expense lines with on-account/payee display metadata.
final dealDirectExpenseDisplayProvider =
    FutureProvider.family<List<DealDirectExpenseLineView>, DealId>((
      ref,
      dealId,
    ) async {
      final lines = await ref.watch(
        dealDirectExpensesStreamProvider(dealId).future,
      );
      if (lines.isEmpty) return const <DealDirectExpenseLineView>[];
      return ref
          .read(expenseServiceProvider)
          .enrichDirectExpenseLinesWithSettlement(lines);
    });

/// Streams freight expense lines specifically for a deal (CT-065).
final dealFreightExpensesStreamProvider =
    StreamProvider.family<List<ExpenseLine>, DealId>((ref, dealId) {
      final service = ref.watch(expenseServiceProvider);
      return service.watchFreightExpensesForDeal(dealId);
    });

/// Streams the aggregated total direct expenses for a specific deal.
final dealDirectExpensesTotalProvider =
    StreamProvider.family<PkrAmount, DealId>((ref, dealId) {
      final service = ref.watch(expenseServiceProvider);
      return service.watchTotalDirectExpensesForDeal(dealId);
    });

/// Streams all expense vouchers with itemized lines (CT-051 / CT-052).
final allExpenseVouchersStreamProvider = StreamProvider<List<ExpenseVoucher>>((
  ref,
) {
  final service = ref.watch(expenseServiceProvider);
  return service.watchAllExpenseVouchers();
});

/// Streams general operating expense vouchers without deal attribution (CT-052).
final generalExpensesStreamProvider = StreamProvider<List<ExpenseVoucher>>((
  ref,
) {
  final service = ref.watch(expenseServiceProvider);
  return service.watchGeneralExpenseVouchers();
});
