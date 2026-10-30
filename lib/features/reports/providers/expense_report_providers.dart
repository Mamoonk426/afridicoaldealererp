import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../models/expense_report_models.dart';
import '../services/expense_report_service.dart';

export '../models/expense_report_models.dart';
export '../services/expense_report_service.dart';

/// Provider for [ExpenseReportService].
final expenseReportServiceProvider = Provider<ExpenseReportService>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return ExpenseReportService(db: db);
});

/// Reactive stream provider for the Expense Report matching [filter].
final expenseReportStreamProvider =
    StreamProvider.family<
      ({List<ExpenseReportItem> items, ExpenseReportSummary summary}),
      ExpenseReportFilter
    >((ref, filter) {
      final service = ref.watch(expenseReportServiceProvider);
      return service.watchExpenseReport(filter);
    });
