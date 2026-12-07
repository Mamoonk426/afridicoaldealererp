import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/accounting/projections_providers.dart';
import '../../../core/identity/identifiers.dart';
import '../../../core/widgets/erp_motion.dart';
import '../../../core/types/rate_per_mt.dart';
import '../../bank_cash/providers/owned_account_providers.dart';
import '../../deliveries/providers/delivery_providers.dart';
import '../../expenses/providers/expense_providers.dart';
import '../../parties/providers/party_providers.dart';
import '../../payments/providers/payment_providers.dart';
import '../../trucks_drivers/providers/truck_driver_providers.dart';
import '../../weighbridge/providers/weighbridge_providers.dart';
import '../providers/deal_providers.dart';

/// Read-only vertical view of the recorded deal behind a trade ledger movement.
class DealLedgerDetailsDialog extends ConsumerWidget {
  const DealLedgerDetailsDialog({super.key, required this.dealId});

  final DealId dealId;

  static Future<void> open(BuildContext context, DealId dealId) =>
      showDialog<void>(
        context: context,
        animationStyle: ErpMotion.dialogStyle(context),
        builder: (_) => DealLedgerDetailsDialog(dealId: dealId),
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final aggregateAsync = ref.watch(dealAggregateStreamProvider(dealId));
    final screenSize = MediaQuery.sizeOf(context);
    final dialogWidth = screenSize.width > 1112
        ? 1080.0
        : screenSize.width - 32;
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      backgroundColor: ErpColors.canvas,
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        width: dialogWidth,
        height: screenSize.height * 0.9,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 16, 0),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Deal details',
                      style: TextStyle(
                        color: ErpColors.charcoal,
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close deal details',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(LucideIcons.x, color: ErpColors.slate),
                  ),
                ],
              ),
            ),
            Expanded(
              child: aggregateAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (error, _) =>
                    Center(child: Text('Could not load deal details: $error')),
                data: (aggregate) => aggregate == null
                    ? const Center(child: Text('Deal record is unavailable.'))
                    : _DealDetailsBody(aggregate: aggregate),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DealDetailsBody extends ConsumerWidget {
  const _DealDetailsBody({required this.aggregate});

  final DealAggregate aggregate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dealId = aggregate.deal.id;
    final parties = ref.watch(allPartiesStreamProvider).valueOrNull ?? const [];
    final trucks = ref.watch(allTrucksStreamProvider).valueOrNull ?? const [];
    final drivers = ref.watch(allDriversStreamProvider).valueOrNull ?? const [];
    final accounts =
        ref.watch(ownedAccountsStreamProvider).valueOrNull ?? const [];
    final settlement = ref.watch(dealSettlementStreamProvider(dealId));
    final profitability = ref.watch(dealProfitabilityStreamProvider(dealId));
    final expenses = ref.watch(dealDirectExpensesStreamProvider(dealId));
    final vouchers = ref.watch(dealVouchersStreamProvider(dealId));
    final delivery = ref.watch(deliveryForDealStreamProvider(dealId));
    final weighments = ref.watch(weighmentsForDealProvider(dealId));
    final purchase = aggregate.purchase;
    final sale = aggregate.sale;

    String partyName(PartyId id) {
      for (final party in parties) {
        if (party.id == id) {
          return party.archivedAt != null
              ? '${party.name} (archived)'
              : party.name;
        }
      }
      return 'Party record unavailable';
    }

    String accountName(AccountId id) {
      for (final account in accounts) {
        if (account.id == id) return account.label;
      }
      return 'Account record unavailable';
    }

    String truckPlate(TruckId? id) {
      if (id == null) return 'Not recorded';
      for (final truck in trucks) {
        if (truck.id == id) {
          return truck.isArchived
              ? '${truck.plateNumber} (archived)'
              : truck.plateNumber;
        }
      }
      return 'Truck record unavailable';
    }

    String driverName(DriverId? id) {
      if (id == null) return 'Not recorded';
      for (final driver in drivers) {
        if (driver.id == id) {
          return driver.isArchived ? '${driver.name} (archived)' : driver.name;
        }
      }
      return 'Driver record unavailable';
    }

    final sections = <Widget>[
      _section('Deal', [
        _field('Reference', aggregate.deal.dealNumber),
        _field('Status', aggregate.deal.status.displayName),
        _field('Created', _date(aggregate.deal.createdAt)),
        if (aggregate.deal.isReversed)
          _field(
            'Reversal reason',
            aggregate.deal.reversalReason ?? 'Not recorded',
          ),
      ]),
      _section(
        'Purchase',
        purchase == null
            ? [const Text('Purchase record unavailable.')]
            : [
                _field('Supplier', partyName(purchase.supplierPartyId)),
                _field('Purchase date', purchase.purchaseDate.formatIso()),
                _field('Mine', purchase.mineName ?? 'Not recorded'),
                _field('Truck', truckPlate(purchase.truckId)),
                _field('Driver', driverName(purchase.driverId)),
                _field('Purchased weight', purchase.purchasedWeight.format()),
                _field(
                  'Purchase rate',
                  RatePerMt.fromPaisa(purchase.ratePaisaPerMt).format(),
                ),
                _field('Purchase total', purchase.totalAmount.format()),
                _field('Status', purchase.status),
              ],
      ),
      _section(
        'Sale',
        sale == null
            ? [const Text('Sale record unavailable.')]
            : [
                _field('Customer', partyName(sale.customerPartyId)),
                _field('Sale date', sale.saleDate.formatIso()),
                _field('Mine number', sale.mineNo ?? 'Not recorded'),
                _field('Sold weight', sale.soldWeight.format()),
                _field(
                  'Sale rate',
                  RatePerMt.fromPaisa(sale.ratePaisaPerMt).format(),
                ),
                _field('Sale total', sale.totalAmount.format()),
                _field('Status', sale.status),
              ],
      ),
      _section(
        'Settlement',
        settlement.when(
          loading: () => [const Text('Loading settlement...')],
          error: (error, _) => [Text('Settlement unavailable: $error')],
          data: (value) => [
            _field('Supplier paid', value.supplierPaidAmount.format()),
            _field(
              'Supplier outstanding',
              value.supplierRemainingBalance.format(),
            ),
            _field(
              'Supplier payment status',
              value.supplierPaymentStatus.displayName,
            ),
            _field('Customer received', value.customerCollectedAmount.format()),
            _field(
              'Customer outstanding',
              value.customerRemainingBalance.format(),
            ),
            _field(
              'Customer collection status',
              value.customerCollectionStatus.displayName,
            ),
          ],
        ),
      ),
      _section(
        'Financial result',
        profitability.when(
          loading: () => [const Text('Loading financial result...')],
          error: (error, _) => [Text('Financial result unavailable: $error')],
          data: (value) => [
            _field('Direct expenses', value.directExpenses.format()),
            _field('Landed COGS', value.totalLandedCogs.format()),
            _field('Revenue', value.revenue?.format() ?? 'Not finalized'),
            _field(
              'Gross profit',
              value.grossProfit?.format() ?? 'Not finalized',
            ),
          ],
        ),
      ),
      _section(
        'Linked payments',
        vouchers.when(
          loading: () => [const Text('Loading payments...')],
          error: (error, _) => [Text('Payments unavailable: $error')],
          data: (items) => items.isEmpty
              ? [const Text('No deal-linked payment recorded.')]
              : [
                  for (final voucher in items)
                    _field(
                      '${voucher.paymentDate.formatIso()} · ${voucher.voucherType.displayName}',
                      '${voucher.amount.format()} · ${accountName(voucher.accountId)}${voucher.isReversed ? ' · Reversed' : ''}${voucher.notes == null ? '' : '\n${voucher.notes}'}',
                    ),
                ],
        ),
      ),
      _section(
        'Direct expenses',
        expenses.when(
          loading: () => [const Text('Loading expenses...')],
          error: (error, _) => [Text('Expenses unavailable: $error')],
          data: (items) => items.isEmpty
              ? [const Text('No direct expense recorded for this deal.')]
              : [
                  for (final line in items)
                    _field(
                      line.category.displayName,
                      '${line.amount.format()}${line.notes == null ? '' : ' · ${line.notes}'}',
                    ),
                ],
        ),
      ),
      _section(
        'Delivery',
        delivery.when(
          loading: () => [const Text('Loading delivery...')],
          error: (error, _) => [Text('Delivery unavailable: $error')],
          data: (record) => record == null
              ? [const Text('No physical delivery confirmation recorded.')]
              : [
                  _field('Status', record.status.displayName),
                  _field('Delivery date', record.deliveryDate.formatIso()),
                  _field('Delivered weight', record.deliveredWeight.format()),
                  _field('Confirmed shortage', record.shortage.format()),
                  _field(
                    'Destination',
                    record.destinationLocation ?? 'Not recorded',
                  ),
                  _field('Receiver', record.receiverName ?? 'Not recorded'),
                  _field(
                    'Receiving slip',
                    record.receivingSlipNumber ?? 'Not recorded',
                  ),
                  if (record.notes != null) _field('Notes', record.notes!),
                ],
        ),
      ),
      _section(
        'Weighments',
        weighments.when(
          loading: () => [const Text('Loading weighments...')],
          error: (error, _) => [Text('Weighments unavailable: $error')],
          data: (items) => items.isEmpty
              ? [const Text('No weighment recorded.')]
              : [
                  for (final record in items)
                    _field(
                      record.weighmentDate.formatIso(),
                      'Net ${record.netWeight.format()} · Shortage ${record.shortage.format()}'
                      '${record.grossWeight == null ? '' : '\nGross ${record.grossWeight!.format()}'}'
                      '${record.tareWeight == null ? '' : ' · Tare ${record.tareWeight!.format()}'}'
                      '${record.scaleName == null ? '' : '\nScale ${record.scaleName}'}'
                      '${record.slipNumber == null ? '' : ' · Slip ${record.slipNumber}'}',
                    ),
                ],
        ),
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        const horizontalPadding = 24.0;
        const gap = 16.0;
        final contentWidth = constraints.maxWidth - horizontalPadding * 2;
        final twoColumns = contentWidth >= 760;
        final cardWidth = twoColumns ? (contentWidth - gap) / 2 : contentWidth;

        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 28),
          child: Wrap(
            spacing: gap,
            runSpacing: gap,
            children: [
              for (var index = 0; index < sections.length; index++)
                SizedBox(
                  width: index == 0 ? contentWidth : cardWidth,
                  child: sections[index],
                ),
            ],
          ),
        );
      },
    );
  }

  static String _date(DateTime value) =>
      value.toLocal().toIso8601String().substring(0, 10);

  Widget _section(String title, List<Widget> details) {
    final (accent, tint) = switch (title) {
      'Purchase' ||
      'Direct expenses' => (ErpColors.amberDark, ErpColors.amberSurface),
      'Sale' ||
      'Financial result' ||
      'Delivery' => (ErpColors.success, ErpColors.successSurface),
      'Settlement' ||
      'Linked payments' => (ErpColors.info, ErpColors.surfaceLow),
      _ => (ErpColors.slate, ErpColors.canvas),
    };

    return DecoratedBox(
      decoration: BoxDecoration(
        color: ErpColors.surface,
        border: Border.all(color: ErpColors.border),
        borderRadius: BorderRadius.circular(ErpRadii.card),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
            decoration: BoxDecoration(
              color: tint,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(ErpRadii.card),
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 4,
                  height: 19,
                  decoration: BoxDecoration(
                    color: accent,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  title,
                  style: TextStyle(
                    color: accent,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(18),
            child: LayoutBuilder(
              builder: (context, constraints) {
                const gap = 16.0;
                final columns = constraints.maxWidth >= 800
                    ? 3
                    : constraints.maxWidth >= 380
                    ? 2
                    : 1;
                final fieldWidth =
                    (constraints.maxWidth - gap * (columns - 1)) / columns;
                return Wrap(
                  spacing: gap,
                  runSpacing: 16,
                  children: [
                    for (final detail in details)
                      SizedBox(width: fieldWidth, child: detail),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _field(String label, String value) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: const TextStyle(fontSize: 12, color: ErpColors.muted)),
      const SizedBox(height: 4),
      Text(
        value,
        style: const TextStyle(
          fontSize: 14,
          color: ErpColors.charcoal,
          fontWeight: FontWeight.w600,
        ),
      ),
    ],
  );
}
