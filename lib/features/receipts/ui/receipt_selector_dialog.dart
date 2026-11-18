import '../../../app/shell/erp_workspace_route.dart';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_theme.dart';
import '../../deals/models/deal_aggregate.dart';
import '../models/receipt_variant.dart';
import 'receipt_view_screen.dart';

/// Workspace page allowing user to choose between the three receipt variants for a deal (CT-040).
///
/// Invariants:
/// - Purchase Only, Sale Only, and Combined are print formats for the SAME saved deal (DL-08).
/// - Sale Only is disabled if the sale is not finalized yet (DL-06).
/// - Combined variant requires explicit internal authorization before exposing cost + selling prices.
/// - Pure read-only action with zero financial ledger side effects.
class ReceiptSelectorDialog extends StatefulWidget {
  const ReceiptSelectorDialog({super.key, required this.aggregate});

  final DealAggregate aggregate;

  @override
  State<ReceiptSelectorDialog> createState() => _ReceiptSelectorDialogState();
}

class _ReceiptSelectorDialogState extends State<ReceiptSelectorDialog> {
  ReceiptVariant _selectedVariant = ReceiptVariant.purchaseOnly;

  @override
  void initState() {
    super.initState();
    // Invariant (CT-077 / Confirmed Decision v5):
    // Customer-facing default is Sale Only for deals with finalized sales.
    // If no sale is finalized yet, default is Purchase Only.
    _selectedVariant = ReceiptVariant.defaultFor(widget.aggregate);
  }

  Future<void> _handleViewReceipt() async {
    final variant = _selectedVariant;
    var isAuthorized = false;

    if (variant == ReceiptVariant.combined) {
      // Require explicit internal authorization choice (CT-040 / CT-077)
      final authorized = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Row(
            children: [
              Icon(LucideIcons.shieldAlert, color: ErpColors.amber, size: 22),
              SizedBox(width: 8),
              Text(
                'Authorize Internal Document',
                style: TextStyle(fontSize: 16),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'The Combined Deal Record exposes confidential internal metrics including supplier purchase rate, '
                'customer selling price, transit shortage, and dealer gross margins.',
                style: TextStyle(fontSize: 13, color: ErpColors.slate),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: ErpColors.amberSurface,
                  borderRadius: BorderRadius.circular(ErpRadii.small),
                  border: Border.all(color: ErpColors.amber),
                ),
                child: const Row(
                  children: [
                    Icon(
                      LucideIcons.alertTriangle,
                      size: 16,
                      color: ErpColors.amber,
                    ),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Do not share this combined document with suppliers or customers.',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: ErpColors.navy,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: ErpColors.navy,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Authorize & View'),
            ),
          ],
        ),
      );

      if (authorized != true) return;
      isAuthorized = true;
    }

    if (!mounted) return;
    Navigator.of(context).pop(); // Close selector dialog

    // Navigate to ReceiptViewScreen
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ErpWorkspaceRoute(
          child: ReceiptViewScreen(
            dealId: widget.aggregate.deal.id,
            initialVariant: variant,
            isAuthorized: isAuthorized,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final deal = widget.aggregate.deal;

    return AlertDialog(
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(LucideIcons.printer, color: ErpColors.navy, size: 22),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Select Document Format (${deal.dealNumber})',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'Each format uses the same saved deal reference. Previewing or printing does not change the transaction.',
            style: TextStyle(
              fontSize: 12,
              color: ErpColors.slate,
              fontWeight: FontWeight.normal,
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: ReceiptVariant.values.map((variant) {
              final isAvailable = variant.isAvailableFor(widget.aggregate);
              final unavailableReason = variant.unavailableReason(
                widget.aggregate,
              );
              final isSelected = _selectedVariant == variant;

              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: InkWell(
                  onTap: isAvailable
                      ? () => setState(() => _selectedVariant = variant)
                      : null,
                  borderRadius: BorderRadius.circular(ErpRadii.control),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: !isAvailable
                          ? Colors.grey.shade50
                          : (isSelected
                                ? ErpColors.amberSurface
                                : Colors.white),
                      borderRadius: BorderRadius.circular(ErpRadii.control),
                      border: Border.all(
                        color: !isAvailable
                            ? Colors.grey.shade200
                            : (isSelected ? ErpColors.amber : ErpColors.border),
                        width: isSelected ? 1.5 : 1.0,
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          margin: const EdgeInsets.only(top: 2),
                          width: 20,
                          height: 20,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: !isAvailable
                                  ? Colors.grey.shade300
                                  : (isSelected
                                        ? ErpColors.navy
                                        : Colors.grey.shade400),
                              width: isSelected ? 6 : 1.5,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Wrap(
                                spacing: 8,
                                runSpacing: 4,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Text(
                                    variant.title,
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 14,
                                      color: isAvailable
                                          ? ErpColors.navy
                                          : ErpColors.slate,
                                    ),
                                  ),
                                  if (variant.isInternalConfidential)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: ErpColors.amberSurface,
                                        borderRadius: BorderRadius.circular(
                                          ErpRadii.small,
                                        ),
                                        border: Border.all(
                                          color: ErpColors.amber,
                                        ),
                                      ),
                                      child: const Text(
                                        'Internal Authorized',
                                        style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w700,
                                          color: ErpColors.navy,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                variant.subtitle,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: isAvailable
                                      ? ErpColors.slate
                                      : Colors.grey.shade400,
                                ),
                              ),
                              if (!isAvailable &&
                                  unavailableReason != null) ...[
                                const SizedBox(height: 6),
                                Row(
                                  children: [
                                    Icon(
                                      LucideIcons.alertCircle,
                                      size: 13,
                                      color: Colors.amber.shade800,
                                    ),
                                    const SizedBox(width: 4),
                                    Expanded(
                                      child: Text(
                                        unavailableReason,
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                          color: Colors.amber.shade900,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton.icon(
          style: ElevatedButton.styleFrom(
            backgroundColor: ErpColors.navy,
            foregroundColor: Colors.white,
          ),
          onPressed: _handleViewReceipt,
          icon: const Icon(LucideIcons.eye, size: 16),
          label: const Text('View Document'),
        ),
      ],
    );
  }
}
