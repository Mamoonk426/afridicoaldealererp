import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../database/app_database.dart';
import '../database/unit_of_work.dart';
import '../identity/identity_providers.dart';
import 'financial_reversal_service.dart';
import 'period_management_service.dart';

export 'financial_reversal_service.dart';

final financialReversalServiceProvider = Provider<FinancialReversalService>((
  ref,
) {
  final db = ref.watch(appDatabaseProvider);
  return FinancialReversalService(
    db: db,
    unitOfWork: ref.watch(unitOfWorkProvider),
    uuidService: ref.watch(uuidServiceProvider),
    periodService: ref.watch(periodManagementServiceProvider),
  );
});

/// Reactive stream of journal entries available for reversal.
final reversibleJournalEntriesStreamProvider =
    StreamProvider<List<JournalEntry>>((ref) {
      final service = ref.watch(financialReversalServiceProvider);
      return service.watchReversibleJournalEntries();
    });

/// Reactive stream of journal lines for a specific entry.
final journalLinesStreamProvider =
    StreamProvider.family<List<JournalLine>, JournalEntryId>((ref, entryId) {
      final service = ref.watch(financialReversalServiceProvider);
      return service.watchJournalLines(entryId);
    });

/// Read-only complete deal cancellation review.
final completeDealReversalCandidatesProvider =
    FutureProvider.autoDispose<List<Deal>>((ref) {
      ref.watch(reversibleJournalEntriesStreamProvider);
      return ref
          .watch(financialReversalServiceProvider)
          .getCompleteDealReversalCandidates();
    });

final completeDealReversalPreviewProvider = FutureProvider.autoDispose
    .family<CompleteDealReversalPreview, DealId>((ref, dealId) {
      return ref
          .watch(financialReversalServiceProvider)
          .previewCompleteDealReversal(dealId);
    });

final contextualReversalImpactProvider = FutureProvider.autoDispose
    .family<FinancialReversalImpact?, String>((ref, id) async {
      final service = ref.watch(financialReversalServiceProvider);
      final entries = await service.getReversibleJournalEntries();
      final entry = entries.where((row) => row.id == id).firstOrNull;
      return entry == null
          ? null
          : await service.getContextualReversalImpact(entry);
    });

final saleReversalEntryIdProvider = FutureProvider.autoDispose
    .family<String?, SaleId>((ref, saleId) async {
      final entries = await ref.watch(
        reversibleJournalEntriesStreamProvider.future,
      );
      final service = ref.watch(financialReversalServiceProvider);
      for (final entry in entries) {
        final impact = await service.getReversalImpact(entry);
        if (impact.type == ReversalDomainType.sale &&
            impact.entityId == saleId.value) {
          return entry.id;
        }
      }
      return null;
    });
