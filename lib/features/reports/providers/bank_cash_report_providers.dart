import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/identity/identifiers.dart';
import '../../../core/types/business_date.dart';
import '../models/bank_cash_report_models.dart';
import '../services/bank_cash_report_service.dart';

export '../models/bank_cash_report_models.dart';
export '../services/bank_cash_report_service.dart';

/// Provider for [BankCashReportService].
final bankCashReportServiceProvider = Provider<BankCashReportService>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return BankCashReportService(db: db);
});

/// Reactive stream provider for dealership-wide liquid funds summary.
final dealershipLiquidFundsStreamProvider =
    StreamProvider.family<
      ({
        List<AccountBalanceSummaryItem> accounts,
        DealershipLiquidFundsSummary summary,
      }),
      BankCashReportFilter
    >((ref, filter) {
      final service = ref.watch(bankCashReportServiceProvider);
      return service.watchDealershipLiquidFundsSummary(filter);
    });

/// Reactive stream provider for a single account's detailed running statement report.
final detailedAccountStatementStreamProvider =
    StreamProvider.family<
      DetailedAccountStatementReport,
      ({
        AccountId accountId,
        BusinessDate? fromDate,
        BusinessDate? toDate,
        String movementTypeFilter,
        String? searchQuery,
      })
    >((ref, params) {
      final service = ref.watch(bankCashReportServiceProvider);
      return service.watchDetailedAccountStatement(
        accountId: params.accountId,
        fromDate: params.fromDate,
        toDate: params.toDate,
        movementTypeFilter: params.movementTypeFilter,
        searchQuery: params.searchQuery,
      );
    });
