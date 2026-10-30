import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/identity/identifiers.dart';
import '../../../core/types/business_date.dart';
import '../models/party_ledger_report_models.dart';
import '../services/party_ledger_report_service.dart';

export '../models/party_ledger_report_models.dart';
export '../services/party_ledger_report_service.dart';

/// Provider for the Party Ledger Report domain service (CT-072).
final partyLedgerReportServiceProvider = Provider<PartyLedgerReportService>((
  ref,
) {
  final db = ref.watch(appDatabaseProvider);
  return PartyLedgerReportService(db: db);
});

/// Reactive stream provider for dealership-wide party balance summaries.
final allPartiesSummaryStreamProvider = StreamProvider.autoDispose
    .family<
      ({
        List<PartyBalanceSummaryItem> items,
        DealershipPartyLedgerSummary summary,
      }),
      PartyLedgerReportFilter
    >((ref, filter) {
      final service = ref.watch(partyLedgerReportServiceProvider);
      return service.watchAllPartiesSummary(filter);
    });

/// Reactive stream provider for a specific party's detailed running ledger statement.
final partyDetailedLedgerStreamProvider = StreamProvider.autoDispose
    .family<
      PartyDetailedLedgerStatement,
      ({PartyId partyId, BusinessDate? fromDate, BusinessDate? toDate})
    >((ref, params) {
      final service = ref.watch(partyLedgerReportServiceProvider);
      return service.watchDetailedPartyLedger(
        partyId: params.partyId,
        fromDate: params.fromDate,
        toDate: params.toDate,
      );
    });
