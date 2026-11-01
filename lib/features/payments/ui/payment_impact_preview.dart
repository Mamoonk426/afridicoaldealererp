import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/accounting/projections_providers.dart';
import '../../../core/identity/identifiers.dart';
import '../../../core/types/pkr_amount.dart';

/// Pure preview from saved balances and the entered amount; never posts a voucher.
class PaymentImpactPreview extends ConsumerWidget {
  const PaymentImpactPreview({
    super.key,
    required this.receiving,
    required this.amountController,
    this.partyId,
    this.accountId,
  });
  final bool receiving;
  final PartyId? partyId;
  final AccountId? accountId;
  final TextEditingController amountController;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final party = partyId == null
        ? null
        : ref
              .watch(partyBalanceProvider(partyId!))
              .valueOrNull
              ?.signedNetBalance;
    final account = accountId == null
        ? null
        : ref
              .watch(accountBalanceProvider(accountId!))
              .valueOrNull
              ?.currentBalance;
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: amountController,
      builder: (context, value, _) {
        final amount = PkrAmount.tryParse(value.text);
        final validAmount = amount != null && amount.isPositive ? amount : null;
        Widget line(
          String label,
          PkrAmount? value, {
          bool emphasis = false,
        }) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(color: ErpColors.muted, fontSize: 13),
                ),
              ),
              const SizedBox(width: 12),
              Flexible(
                child: Text(
                  value?.formatPkr() ?? '—',
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    fontWeight: emphasis ? FontWeight.w700 : FontWeight.w600,
                    color: ErpColors.charcoal,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
        );
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Payment Impact Preview',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                const Text(
                  'Review the expected balance changes before recording.',
                  style: TextStyle(color: ErpColors.muted, fontSize: 13),
                ),
                const SizedBox(height: 20),
                const Divider(),
                const SizedBox(height: 16),
                const Text(
                  'Party Balance',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                line('Current net balance', party),
                line(
                  receiving ? 'Payment received' : 'Payment made',
                  validAmount,
                ),
                line(
                  'Net balance after',
                  party == null || validAmount == null
                      ? null
                      : (receiving ? party - validAmount : party + validAmount),
                  emphasis: true,
                ),
                const SizedBox(height: 20),
                const Divider(),
                const SizedBox(height: 16),
                Text(
                  receiving ? 'Receiving Account' : 'Paying Account',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                line('Current account balance', account),
                line(receiving ? 'Money in' : 'Money out', validAmount),
                line(
                  'Account balance after',
                  account == null || validAmount == null
                      ? null
                      : (receiving
                            ? account + validAmount
                            : account - validAmount),
                  emphasis: true,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class TransferImpactPreview extends ConsumerWidget {
  const TransferImpactPreview({
    super.key,
    this.sourceId,
    this.destinationId,
    required this.amountController,
  });
  final AccountId? sourceId;
  final AccountId? destinationId;
  final TextEditingController amountController;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final source = sourceId == null
        ? null
        : ref
              .watch(accountBalanceProvider(sourceId!))
              .valueOrNull
              ?.currentBalance;
    final destination = destinationId == null
        ? null
        : ref
              .watch(accountBalanceProvider(destinationId!))
              .valueOrNull
              ?.currentBalance;
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: amountController,
      builder: (context, value, _) {
        final amount = PkrAmount.tryParse(value.text);
        final valid = amount != null && amount.isPositive;
        Widget balance(String label, PkrAmount? value) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(color: ErpColors.muted, fontSize: 13),
              ),
              const SizedBox(height: 6),
              Text(
                value?.formatPkr() ?? '—',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ],
          ),
        );
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Balance Impact Preview',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 16),
                const Divider(),
                balance('Source Account Balance', source),
                balance(
                  'Source Balance After Transfer',
                  source == null || !valid ? null : source - amount,
                ),
                const Divider(),
                balance('Destination Account Balance', destination),
                balance(
                  'Destination Balance After Transfer',
                  destination == null || !valid ? null : destination + amount,
                ),
                const Divider(),
                const SizedBox(height: 16),
                const Text(
                  'Transfers between your accounts do not count as income or expense.',
                  style: TextStyle(color: ErpColors.muted, fontSize: 13),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
