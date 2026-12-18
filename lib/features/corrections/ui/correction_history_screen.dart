import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/identity/identifiers.dart';
import '../providers/correction_providers.dart';

/// Read-only correction history showing original, reversal and replacement links.
class CorrectionHistoryScreen extends ConsumerWidget {
  const CorrectionHistoryScreen({super.key, this.dealId});

  final DealId? dealId;

  static Future<void> open(BuildContext context, {DealId? dealId}) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CorrectionHistoryScreen(dealId: dealId),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final historyAsync = dealId == null
        ? ref.watch(correctionHistoryStreamProvider)
        : ref.watch(dealCorrectionHistoryStreamProvider(dealId!));

    return Scaffold(
      appBar: AppBar(title: const Text('Correction History')),
      body: historyAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text('Could not load correction history: $error'),
          ),
        ),
        data: (records) {
          if (records.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'No posted transaction corrections yet.',
                  style: TextStyle(color: ErpColors.muted),
                ),
              ),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: records.length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (context, index) =>
                _CorrectionHistoryCard(record: records[index]),
          );
        },
      ),
    );
  }
}

class _CorrectionHistoryCard extends ConsumerWidget {
  const _CorrectionHistoryCard({required this.record});

  final TransactionCorrectionRecord record;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reverseSync = record.reversalOperationId == null
        ? null
        : ref.watch(correctionSyncInfoProvider(record.reversalOperationId!));
    final replacementSync = record.replacementOperationId == null
        ? null
        : ref.watch(correctionSyncInfoProvider(record.replacementOperationId!));

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  LucideIcons.rotateCcw,
                  size: 18,
                  color: ErpColors.navy,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _typeLabel(record.transactionType),
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: ErpColors.charcoal,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: ErpColors.successSurface,
                    borderRadius: BorderRadius.circular(ErpRadii.control),
                  ),
                  child: Text(
                    record.hasReplacement ? 'Reversed & Replaced' : 'Reversed',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: ErpColors.success,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              'Reason: ${record.reason}',
              style: const TextStyle(color: ErpColors.charcoal),
            ),
            const SizedBox(height: 6),
            Text(
              'Posting date: ${record.postingDate.formatIso()}',
              style: const TextStyle(fontSize: 12, color: ErpColors.muted),
            ),
            const SizedBox(height: 12),
            _LinkRow(
              label: 'Original',
              value: record.originalTransactionId,
              operationId: record.originalOperationId,
            ),
            _LinkRow(
              label: 'Reversal journal',
              value: record.reversalJournalEntryId ?? '—',
              operationId: record.reversalOperationId,
              syncAsync: reverseSync,
            ),
            if (record.hasReplacement)
              _LinkRow(
                label: 'Replacement',
                value: record.replacementTransactionId ?? '—',
                operationId: record.replacementOperationId,
                syncAsync: replacementSync,
              ),
          ],
        ),
      ),
    );
  }

  String _typeLabel(String type) {
    return switch (type) {
      'purchase' => 'Purchase',
      'sale' => 'Sale',
      'customer_receipt' => 'Customer Receipt',
      'supplier_payment' => 'Supplier Payment',
      'internal_transfer' => 'Internal Transfer',
      'owner_drawing' => 'Owner Drawing',
      'direct_expense' => 'Direct Expense',
      'general_expense' => 'General Expense',
      'shortage' => 'Shortage Adjustment',
      'journal_entry' => 'Journal Entry',
      _ => 'Transaction',
    };
  }
}

class _LinkRow extends StatelessWidget {
  const _LinkRow({
    required this.label,
    required this.value,
    this.operationId,
    this.syncAsync,
  });

  final String label;
  final String value;
  final String? operationId;
  final AsyncValue<TransactionCorrectionSyncInfo>? syncAsync;

  @override
  Widget build(BuildContext context) {
    final syncLabel = syncAsync?.when(
      loading: () => 'Checking sync…',
      error: (_, _) => 'Sync unknown',
      data: (info) => switch (info.state) {
        CorrectionSyncState.synced => 'Synced',
        CorrectionSyncState.pending => 'Waiting to sync',
        CorrectionSyncState.failed => 'Sync failed',
        CorrectionSyncState.notFound => 'Not queued',
      },
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 112,
            child: Text(
              label,
              style: const TextStyle(fontSize: 12, color: ErpColors.muted),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontSize: 12),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (syncLabel != null)
            Padding(
              padding: const EdgeInsets.only(left: 8),
              child: Text(
                syncLabel,
                style: const TextStyle(fontSize: 11, color: ErpColors.muted),
              ),
            ),
        ],
      ),
    );
  }
}
