import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/accounting/projections_providers.dart';
import '../../payments/ui/make_payment_dialog.dart';
import '../../payments/ui/receive_payment_dialog.dart';
import '../models/party.dart';

/// Modal dialog displaying the authoritative unified signed ledger statement for a party (CT-043 / FN-01).
///
/// Invariants:
/// - Deterministic running balance:
///   - Positive (+) = Receivable (party owes dealer money).
///   - Negative (-) = Payable / Advance position (dealer owes party money).
///   - Zero (0) = Settled.
/// - Every transaction row displays date, description, debit (+), credit (-), signed effect, and running signed balance.
/// - Unreferenced vouchers and deal-referenced vouchers both contribute to the party's unified signed ledger (FN-04).
class PartyLedgerDialog extends ConsumerWidget {
  const PartyLedgerDialog({super.key, required this.party});

  final Party party;

  /// Shows the party ledger dialog modally.
  static Future<void> show(BuildContext context, {required Party party}) {
    return showDialog<void>(
      context: context,
      builder: (ctx) => PartyLedgerDialog(party: party),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final statementAsync = ref.watch(
      partyLedgerStatementStreamProvider(party.id),
    );

    return Dialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(ErpRadii.card),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          maxWidth: 960,
          maxHeight: 750,
          minWidth: 600,
        ),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              _buildHeader(context),
              const SizedBox(height: 20),

              // Summary KPI Cards
              statementAsync.when(
                loading: () => const Center(child: LinearProgressIndicator()),
                error: (err, _) => Text(
                  'Error loading ledger: $err',
                  style: const TextStyle(color: ErpColors.error),
                ),
                data: (statement) => _buildSummaryCards(statement),
              ),
              const SizedBox(height: 20),

              // Ledger Transactions Table
              Expanded(
                child: statementAsync.when(
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (err, _) => Center(
                    child: Text(
                      'Failed to load ledger: $err',
                      style: const TextStyle(color: ErpColors.error),
                    ),
                  ),
                  data: (statement) => _buildTransactionsView(statement),
                ),
              ),

              const SizedBox(height: 16),
              // Footer
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Expanded(
                    child: Text(
                      'FN-01 Invariant: Sale (+), Purchase (-), Receipt (-), Payment (+). Running balance is deterministic.',
                      style: TextStyle(fontSize: 12, color: ErpColors.muted),
                    ),
                  ),
                  const SizedBox(width: 12),
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Close'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    LucideIcons.bookOpen,
                    size: 22,
                    color: ErpColors.navy,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      party.name,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: ErpColors.charcoal,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 4,
                children: [
                  if (party.phone != null && party.phone!.isNotEmpty)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          LucideIcons.phone,
                          size: 13,
                          color: ErpColors.slate,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          party.phone!,
                          style: const TextStyle(
                            fontSize: 13,
                            color: ErpColors.slate,
                          ),
                        ),
                      ],
                    ),
                  if (party.isSupplier) _buildTag('Supplier', ErpColors.info),
                  if (party.isCustomer)
                    _buildTag('Customer', ErpColors.success),
                  if (party.isTransporter)
                    _buildTag('Transporter', ErpColors.amber),
                  if (party.isMiner) _buildTag('Miner', ErpColors.slate),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(width: 16),

        // Quick Action Buttons
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            if (party.isCustomer || !party.isSupplier)
              OutlinedButton.icon(
                icon: const Icon(LucideIcons.arrowDownLeft, size: 14),
                label: const Text('Receive Payment'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: ErpColors.success,
                  side: const BorderSide(color: ErpColors.success),
                ),
                onPressed: () {
                  ReceivePaymentDialog.show(
                    context,
                    preselectedPartyId: party.id,
                  );
                },
              ),
            if (party.isSupplier || !party.isCustomer)
              OutlinedButton.icon(
                icon: const Icon(LucideIcons.arrowUpRight, size: 14),
                label: const Text('Make Payment'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: ErpColors.error,
                  side: const BorderSide(color: ErpColors.error),
                ),
                onPressed: () {
                  MakePaymentDialog.show(context, preselectedPartyId: party.id);
                },
              ),
            IconButton(
              icon: const Icon(LucideIcons.x, size: 20),
              tooltip: 'Close',
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildSummaryCards(PartyLedgerStatement statement) {
    final balance = statement.closingSignedBalance;
    final isPositive = statement.isReceivable;
    final isNegative = statement.isPayable;

    final balanceColor = isPositive
        ? ErpColors.success
        : isNegative
        ? ErpColors.error
        : ErpColors.charcoal;

    final statusText = isPositive
        ? 'Receivable (Party owes dealer)'
        : isNegative
        ? 'Payable / Advance (Dealer owes party)'
        : 'Settled (Zero balance)';

    final formattedBalance = isPositive
        ? '+${balance.format()}'
        : balance.format();

    return Row(
      children: [
        // Debits
        Expanded(
          child: _SummaryBox(
            title: 'Total Debits (+)',
            value: statement.totalDebits.format(),
            subtitle: 'Sales & Payments Made',
            color: ErpColors.navy,
          ),
        ),
        const SizedBox(width: 12),

        // Credits
        Expanded(
          child: _SummaryBox(
            title: 'Total Credits (-)',
            value: statement.totalCredits.format(),
            subtitle: 'Purchases & Receipts Collected',
            color: ErpColors.slate,
          ),
        ),
        const SizedBox(width: 12),

        // Closing Unified Balance
        Expanded(
          child: _SummaryBox(
            title: 'Closing Net Balance',
            value: formattedBalance,
            subtitle: statusText,
            color: balanceColor,
            isHighlight: true,
          ),
        ),
      ],
    );
  }

  Widget _buildTransactionsView(PartyLedgerStatement statement) {
    if (statement.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              LucideIcons.fileSpreadsheet,
              size: 48,
              color: ErpColors.slate.withValues(alpha: 0.4),
            ),
            const SizedBox(height: 12),
            const Text(
              'No posted ledger transactions found for this party.',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: ErpColors.slate,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Transactions appear here automatically when purchases, sales, or payments are confirmed.',
              style: TextStyle(fontSize: 12, color: ErpColors.muted),
            ),
          ],
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(ErpRadii.control),
        border: Border.all(color: ErpColors.border),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(ErpRadii.control),
        child: SingleChildScrollView(
          scrollDirection: Axis.vertical,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 720),
              child: DataTable(
                headingRowColor: WidgetStateProperty.all(ErpColors.surfaceLow),
                horizontalMargin: 16,
                columnSpacing: 20,
                columns: const [
                  DataColumn(
                    label: Text(
                      'Date',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  DataColumn(
                    label: Text(
                      'Description',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  DataColumn(
                    label: Text(
                      'Debit (+)',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                    numeric: true,
                  ),
                  DataColumn(
                    label: Text(
                      'Credit (-)',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                    numeric: true,
                  ),
                  DataColumn(
                    label: Text(
                      'Net Effect',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                    numeric: true,
                  ),
                  DataColumn(
                    label: Text(
                      'Running Balance',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                    numeric: true,
                  ),
                ],
                rows: statement.entries.map((entry) {
                  final effect = entry.signedEffect;
                  final isPositiveEffect = entry.isPositiveEffect;
                  final isNegativeEffect = entry.isNegativeEffect;

                  final effectColor = isPositiveEffect
                      ? ErpColors.success
                      : isNegativeEffect
                      ? ErpColors.error
                      : ErpColors.slate;

                  final effectLabel = isPositiveEffect
                      ? '+${effect.format()}'
                      : effect.format();

                  final runningBal = entry.runningSignedBalance;
                  final runningColor = runningBal.isPositive
                      ? ErpColors.success
                      : runningBal.isNegative
                      ? ErpColors.error
                      : ErpColors.charcoal;

                  final runningLabel = runningBal.isPositive
                      ? '+${runningBal.format()}'
                      : runningBal.format();

                  return DataRow(
                    cells: [
                      DataCell(
                        Text(
                          entry.accountingDate,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      DataCell(
                        Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              entry.entryMemo,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            if (entry.lineMemo != null &&
                                entry.lineMemo!.isNotEmpty)
                              Text(
                                entry.lineMemo!,
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: ErpColors.muted,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                          ],
                        ),
                      ),
                      DataCell(
                        Text(
                          entry.debit.isPositive ? entry.debit.format() : '—',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: ErpColors.navy,
                          ),
                        ),
                      ),
                      DataCell(
                        Text(
                          entry.credit.isPositive ? entry.credit.format() : '—',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: ErpColors.slate,
                          ),
                        ),
                      ),
                      DataCell(
                        Text(
                          effectLabel,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: effectColor,
                          ),
                        ),
                      ),
                      DataCell(
                        Text(
                          runningLabel,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: runningColor,
                          ),
                        ),
                      ),
                    ],
                  );
                }).toList(),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTag(String label, Color color) {
    return Container(
      margin: const EdgeInsets.only(right: 4),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}

class _SummaryBox extends StatelessWidget {
  const _SummaryBox({
    required this.title,
    required this.value,
    required this.subtitle,
    required this.color,
    this.isHighlight = false,
  });

  final String title;
  final String value;
  final String subtitle;
  final Color color;
  final bool isHighlight;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isHighlight
            ? color.withValues(alpha: 0.05)
            : ErpColors.surfaceLow,
        borderRadius: BorderRadius.circular(ErpRadii.control),
        border: Border.all(
          color: isHighlight ? color.withValues(alpha: 0.3) : ErpColors.border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: ErpColors.muted,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: color,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            style: const TextStyle(fontSize: 11, color: ErpColors.slate),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}
