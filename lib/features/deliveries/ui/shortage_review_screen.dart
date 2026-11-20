import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/shell/erp_workflow_screen.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/erp_toast.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/identity/identifiers.dart';
import '../../../core/types/business_date.dart';
import '../../../core/types/pkr_amount.dart';
import '../../deals/providers/deal_providers.dart';
import '../providers/delivery_providers.dart';

/// Commercial review and approval page for delivery shortages (CT-063 / CT-064).
///
/// Invariants (PRD-OPS-03 / OP-04 / OP-05 / CT-063 / CT-064 Confirmed Decision):
/// - Compares expected loading weight vs actual verified destination weight.
/// - Dealer bears confirmed weighbridge shortage: party balances remain unchanged.
/// - Shortage is valued at attributable purchase cost basis.
/// - Once approved, posts an attributable-cost loss/COGS reclassification voucher.
class ShortageReviewScreen extends ConsumerStatefulWidget {
  const ShortageReviewScreen({
    super.key,
    required this.dealId,
    required this.delivery,
  });

  final DealId dealId;
  final DeliveryRecord delivery;

  /// Opens the shortage review workspace page.
  static Future<bool?> open(
    BuildContext context, {
    required DealId dealId,
    required DeliveryRecord delivery,
  }) {
    return ErpWorkflowScreen.open<bool>(
      context,
      routeName: '/deals/${dealId.value}/shortage-review',
      builder: (ctx) =>
          ShortageReviewScreen(dealId: dealId, delivery: delivery),
    );
  }

  @override
  ConsumerState<ShortageReviewScreen> createState() =>
      _ShortageReviewScreenState();
}

class _ShortageReviewScreenState extends ConsumerState<ShortageReviewScreen> {
  final _notesController = TextEditingController();
  BusinessDate _reviewDate = BusinessDate.today();
  bool _isSubmitting = false;
  String? _errorMessage;

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _approve() async {
    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      final deliveryService = ref.read(deliveryServiceProvider);
      await deliveryService.approveShortage(
        deliveryId: widget.delivery.id,
        reviewDate: _reviewDate,
        notes: _notesController.text.trim().isNotEmpty
            ? _notesController.text.trim()
            : null,
      );

      // Refresh deal detail and delivery providers
      ref.invalidate(dealAggregateProvider(widget.dealId));
      ref.invalidate(deliveryForDealStreamProvider(widget.dealId));
      ref.invalidate(allDeliveriesStreamProvider);

      if (mounted) {
        Navigator.of(context).pop(true);
        ErpToast.success(
          context,
          title: 'Shortage Approved',
          message:
              'Shortage approved and accounting voucher posted successfully.',
        );
      }
    } on AppFailure catch (e) {
      if (mounted) {
        ErpToast.error(context, title: 'Approval Failed', message: e.message);
        setState(() {
          _isSubmitting = false;
          _errorMessage = e.message;
        });
      }
    } catch (e) {
      if (mounted) {
        ErpToast.error(context, title: 'Error', message: e.toString());
        setState(() {
          _isSubmitting = false;
          _errorMessage = 'Failed to approve shortage: $e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final dealAsync = ref.watch(dealAggregateProvider(widget.dealId));
    final screenWidth = MediaQuery.sizeOf(context).width;

    return ErpWorkflowScreen(
      showTitle: false,
      title: 'Delivery shortage review',
      child: SingleChildScrollView(
        child: Padding(
          padding: EdgeInsets.all(screenWidth < 360 ? 14.0 : 24.0),
          child: dealAsync.when(
            loading: () => const SizedBox(
              height: 200,
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (err, _) => SizedBox(
              height: 200,
              child: Center(child: Text('Error loading deal: $err')),
            ),
            data: (aggregate) {
              if (aggregate == null || aggregate.purchase == null) {
                return const SizedBox(
                  height: 200,
                  child: Center(
                    child: Text('Deal purchase information not available.'),
                  ),
                );
              }

              final purchase = aggregate.purchase!;
              final shortageKg = widget.delivery.shortage.inKg;
              final purchaseRatePaisa = purchase.ratePaisaPerMt;
              final attributableCostPaisa =
                  (shortageKg * purchaseRatePaisa / 1000).round();
              final attributableCost = PkrAmount.fromPaisa(
                attributableCostPaisa,
              );

              return SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Header
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Colors.amber.shade100,
                            borderRadius: BorderRadius.circular(ErpRadii.small),
                          ),
                          child: Icon(
                            LucideIcons.scale,
                            size: 24,
                            color: Colors.amber.shade900,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Shortage Review & Approval',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: ErpColors.navy,
                                ),
                              ),
                              Text(
                                'Deal ${aggregate.deal.dealNumber}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: ErpColors.slate,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 24),

                    // Weight Comparison Table
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: ErpColors.slate.withValues(alpha: 0.05),
                        borderRadius: BorderRadius.circular(ErpRadii.small),
                        border: Border.all(
                          color: ErpColors.slate.withValues(alpha: 0.15),
                        ),
                      ),
                      child: Column(
                        children: [
                          _MetricRow(
                            label: 'Loaded Purchase Weight',
                            value:
                                '${purchase.purchasedWeight.format()} (${purchase.purchasedWeight.inKg} kg)',
                          ),
                          const SizedBox(height: 8),
                          _MetricRow(
                            label: 'Verified Delivered Weight',
                            value:
                                '${widget.delivery.deliveredWeight.format()} (${widget.delivery.deliveredWeight.inKg} kg)',
                          ),
                          const Divider(height: 16),
                          _MetricRow(
                            label: 'Transit Shortage',
                            value:
                                '-${widget.delivery.shortage.format()} (-$shortageKg kg)',
                            valueColor: ErpColors.error,
                            isBold: true,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Cost Basis & Valuation
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.blue.shade50,
                        borderRadius: BorderRadius.circular(ErpRadii.small),
                        border: Border.all(color: Colors.blue.shade200),
                      ),
                      child: Column(
                        children: [
                          _MetricRow(
                            label: 'Purchase Cost Basis (Rate / MT)',
                            value: PkrAmount.fromPaisa(purchaseRatePaisa)
                                .format(),
                          ),
                          const SizedBox(height: 8),
                          _MetricRow(
                            label: 'Attributable Shortage Loss',
                            value: attributableCost.format(),
                            valueColor: Colors.blue.shade900,
                            isBold: true,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Policy Confirmation Notice
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.amber.shade50,
                        borderRadius: BorderRadius.circular(ErpRadii.small),
                        border: Border.all(color: Colors.amber.shade300),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                LucideIcons.shieldAlert,
                                size: 16,
                                color: Colors.amber.shade900,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Confirmed Accounting Policy (OP-04 & OP-05)',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.amber.shade900,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            '• Dealer bears physical weighbridge shortage.\n'
                            '• Supplier and customer balances remain strictly unchanged.\n'
                            '• Posting this voucher recognizes operational shortage loss once without duplicate cost recognition.',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: ErpColors.navy,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Accounting Effective Date Picker
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 12,
                      runSpacing: 6,
                      children: [
                        const Text(
                          'Voucher Date:',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                        OutlinedButton.icon(
                          icon: const Icon(LucideIcons.calendar, size: 16),
                          label: Text(_reviewDate.formatIso()),
                          onPressed: () async {
                            final picked = await showDatePicker(
                              context: context,
                              initialDate: _reviewDate.toDateTime(),
                              firstDate: DateTime(2020),
                              lastDate: DateTime(2035),
                            );
                            if (picked != null) {
                              setState(() {
                                _reviewDate = BusinessDate.fromDateTime(picked);
                              });
                            }
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // Review Notes
                    TextField(
                      controller: _notesController,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Review Notes / Commercial Explanation',
                        hintText: 'e.g., Verified weighbridge discrepancy at mill gate.',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),

                    if (_errorMessage != null) ...[
                      const SizedBox(height: 12),
                      Text(
                        _errorMessage!,
                        style: const TextStyle(
                          color: ErpColors.error,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],

                    const SizedBox(height: 20),

                    // Action buttons
                    LayoutBuilder(
                      builder: (context, actionConstraints) {
                        final isCompact = actionConstraints.maxWidth < 420;
                        if (isCompact) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              ElevatedButton.icon(
                                icon: _isSubmitting
                                    ? const SizedBox(
                                        width: 16,
                                        height: 16,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.white,
                                        ),
                                      )
                                    : const Icon(
                                        LucideIcons.checkCheck,
                                        size: 18,
                                      ),
                                label: const FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    'Approve & Post Shortage Voucher',
                                  ),
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: ErpColors.navy,
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 14,
                                    horizontal: 16,
                                  ),
                                ),
                                onPressed: _isSubmitting ? null : _approve,
                              ),
                              const SizedBox(height: 8),
                              OutlinedButton(
                                onPressed: _isSubmitting
                                    ? null
                                    : () => Navigator.of(context).pop(false),
                                child: const Text('Cancel'),
                              ),
                            ],
                          );
                        }
                        return Wrap(
                          alignment: WrapAlignment.end,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 12,
                          runSpacing: 8,
                          children: [
                            OutlinedButton(
                              onPressed: _isSubmitting
                                  ? null
                                  : () => Navigator.of(context).pop(false),
                              child: const Text('Cancel'),
                            ),
                            ElevatedButton.icon(
                              icon: _isSubmitting
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Icon(
                                      LucideIcons.checkCheck,
                                      size: 18,
                                    ),
                              label: const Text(
                                'Approve & Post Shortage Voucher',
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: ErpColors.navy,
                                foregroundColor: Colors.white,
                              ),
                              onPressed: _isSubmitting ? null : _approve,
                            ),
                          ],
                        );
                      },
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _MetricRow extends StatelessWidget {
  const _MetricRow({
    required this.label,
    required this.value,
    this.valueColor,
    this.isBold = false,
  });

  final String label;
  final String value;
  final Color? valueColor;
  final bool isBold;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      runSpacing: 2,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 13,
            color: isBold ? ErpColors.navy : ErpColors.muted,
            fontWeight: isBold ? FontWeight.w600 : FontWeight.normal,
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 13,
            fontWeight: isBold ? FontWeight.bold : FontWeight.w500,
            color: valueColor ?? ErpColors.navy,
          ),
        ),
      ],
    );
  }
}
