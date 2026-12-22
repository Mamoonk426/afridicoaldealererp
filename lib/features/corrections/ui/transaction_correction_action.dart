import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/accounting/financial_reversal_service.dart';
import '../../../core/types/business_date.dart';
import '../../../core/widgets/erp_components.dart';
import '../providers/correction_providers.dart';
import 'transaction_correction_wizard.dart';

/// Whether a journal impact can use the shared transaction correction
/// workflow. Purchases and sales have domain-specific editable replacement
/// forms, while payments, receipts, expenses and owner drawings use their
/// corresponding atomic correction handlers. Shortages and journal-only
/// entries remain on their restricted workflows.
bool shouldUseAtomicTransactionCorrection(
  ReversalDomainType type, {
  String? dealId,
}) {
  return switch (type) {
    ReversalDomainType.purchase => true,
    ReversalDomainType.sale => true,
    ReversalDomainType.paymentVoucher => true,
    ReversalDomainType.ownerDrawing => true,
    ReversalDomainType.expenseVoucher => true,
    _ => false,
  };
}

/// Transaction-level reverse action backed by the atomic correction service.
///
/// The original posted record remains immutable; a linked reversal is created.
class TransactionCorrectionAction extends ConsumerWidget {
  const TransactionCorrectionAction({
    required this.operationId,
    super.key,
    this.compact = false,
  });

  final String operationId;
  final bool compact;

  Future<void> _correct(BuildContext context, WidgetRef ref) async {
    final service = ref.read(transactionCorrectionServiceProvider);
    try {
      final preview = await service.previewCorrection(
        originalOperationId: operationId,
      );
      if (!context.mounted) return;

      final transactionType = preview.target.transactionType;
      final wizardTypes = {
        'purchase',
        'sale',
        'internal_transfer',
        'customer_receipt',
        'supplier_payment',
        'direct_expense',
        'general_expense',
      };
      if (wizardTypes.contains(transactionType)) {
        await TransactionCorrectionWizard.open(
          context,
          originalOperationId: operationId,
        );
        return;
      }

      final reason = await _showReasonDialog(context, transactionType);
      if (reason == null || !context.mounted) return;

      final result = await service.correctTransaction(
        originalOperationId: operationId,
        reason: reason,
        postingDate: BusinessDate.today(),
      );
      ref.invalidate(correctionHistoryStreamProvider);
      if (!context.mounted) return;

      if (result.warning != null && result.warning!.trim().isNotEmpty) {
        _showWarningDialog(context, result.warning!);
      }
      if (!context.mounted) return;

      // Show success feedback
      if (result.correction.hasReplacement) {
        ErpToast.success(
          context,
          title: 'Correction posted',
          message:
              'Original transaction reversed and replacement posted. '
              'Correction ID: ${result.correction.id}',
        );
      } else {
        ErpToast.success(
          context,
          title: 'Transaction reversed',
          message: 'A linked reversal was posted. The original record was preserved.',
        );
      }
    } catch (error) {
      if (!context.mounted) return;
      ErpToast.error(
        context,
        title: 'Correction failed',
        message: error.toString(),
      );
    }
  }

  Future<String?> _showReasonDialog(
    BuildContext context,
    String transactionType,
  ) async {
    return showDialog<String>(
      context: context,
      builder: (dialogContext) =>
          _CorrectionReasonDialog(transactionType: transactionType),
    );
  }

  void _showWarningDialog(BuildContext context, String warning) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: const Icon(LucideIcons.alertTriangle, color: ErpColors.warning),
        title: const Text('Correction posted with a warning'),
        content: Text(warning),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (compact) {
      return IconButton(
        tooltip: 'Correct or reverse transaction',
        onPressed: () => _correct(context, ref),
        icon: const Icon(LucideIcons.rotateCcw, color: ErpColors.error),
      );
    }
    return OutlinedButton.icon(
      onPressed: () => _correct(context, ref),
      icon: const Icon(LucideIcons.rotateCcw, size: 16),
      label: const Text('Correct or reverse transaction'),
      style: OutlinedButton.styleFrom(foregroundColor: ErpColors.error),
    );
  }
}

/// Dialog for entering the correction reason (minimum 5 characters).
class _CorrectionReasonDialog extends StatefulWidget {
  const _CorrectionReasonDialog({required this.transactionType});

  final String transactionType;

  @override
  State<_CorrectionReasonDialog> createState() =>
      _CorrectionReasonDialogState();
}

class _CorrectionReasonDialogState extends State<_CorrectionReasonDialog> {
  final _controller = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Reverse posted transaction'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Type: ${widget.transactionType.replaceAll('_', ' ')}'),
          const SizedBox(height: 12),
          const Text(
            'This posts a linked reversal. The original transaction remains unchanged. '
            'This action does not create a replacement transaction; enter the corrected transaction separately after reviewing the reversal.',
            style: TextStyle(color: ErpColors.muted, fontSize: 13),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _controller,
            autofocus: true,
            minLines: 2,
            maxLines: 4,
            decoration: InputDecoration(
              labelText: 'Reason (required)',
              hintText: 'Explain why this transaction is incorrect',
              errorText: _error,
              border: const OutlineInputBorder(),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            final reason = _controller.text.trim();
            if (reason.length < 5) {
              setState(() => _error = 'Enter at least 5 characters.');
              return;
            }
            Navigator.of(context).pop(reason);
          },
          child: const Text('Post reversal'),
        ),
      ],
    );
  }
}
