import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:printing/printing.dart';

import '../../../app/shell/erp_workflow_screen.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/erp_components.dart';
import '../../../core/identity/identifiers.dart';
import '../../../core/types/pkr_amount.dart';
import '../../../core/types/rate_per_mt.dart';
import '../../deals/providers/deal_providers.dart';
import '../../expenses/providers/expense_providers.dart';
import '../../parties/providers/party_providers.dart';
import '../../settings/providers/settings_providers.dart';
import '../../trucks_drivers/providers/truck_driver_providers.dart';
import '../providers/receipt_providers.dart';

/// Screen rendering the three receipt document views for a deal (CT-040).
///
/// Invariants:
/// - Purchase Only, Sale Only, and Combined render the SAME saved deal reference (DL-08).
/// - Printing or viewing is a pure read with ZERO financial ledger side effects.
/// - Sale Only is disabled if the sale is not finalized (DL-06).
/// - Combined variant requires internal authorization choice to expose cost + selling prices (CT-040 / CT-077).
class ReceiptViewScreen extends ConsumerStatefulWidget {
  const ReceiptViewScreen({
    super.key,
    required this.dealId,
    required this.initialVariant,
    this.isAuthorized = false,
  });

  final DealId dealId;
  final ReceiptVariant initialVariant;
  final bool isAuthorized;

  @override
  ConsumerState<ReceiptViewScreen> createState() => _ReceiptViewScreenState();
}

class _ReceiptViewScreenState extends ConsumerState<ReceiptViewScreen> {
  late ReceiptVariant _currentVariant;
  late bool _isAuthorized;

  @override
  void initState() {
    super.initState();
    // Invariant (CT-077): Both cost and selling price not exposed without explicit internal choice.
    if (widget.initialVariant == ReceiptVariant.combined &&
        !widget.isAuthorized) {
      _currentVariant = ReceiptVariant.saleOnly;
      _isAuthorized = false;
    } else {
      _currentVariant = widget.initialVariant;
      _isAuthorized = widget.isAuthorized;
    }
  }

  Future<void> _switchVariant(
    ReceiptVariant targetVariant,
    DealAggregate aggregate,
  ) async {
    if (!targetVariant.isAvailableFor(aggregate)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            targetVariant.unavailableReason(aggregate) ??
                'Format not available.',
          ),
          backgroundColor: ErpColors.error,
        ),
      );
      return;
    }

    if (targetVariant == ReceiptVariant.combined && !_isAuthorized) {
      final authorized = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const ErpResponsiveRow(
            children: [
              Icon(LucideIcons.shieldAlert, color: ErpColors.amber, size: 22),
              SizedBox(width: 8),
              Text(
                'Authorize Internal Document',
                style: TextStyle(fontSize: 16),
              ),
            ],
          ),
          content: const Text(
            'The Combined Deal Record exposes confidential internal metrics including supplier purchase rate, '
            'customer selling price, transit shortage, and dealer gross margins.\n\n'
            'Do you authorize displaying this internal document?',
            style: TextStyle(fontSize: 13, color: ErpColors.slate),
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
      setState(() {
        _isAuthorized = true;
        _currentVariant = targetVariant;
      });
      return;
    }

    setState(() => _currentVariant = targetVariant);
  }

  Future<void> _handlePrintPdf({
    required DealAggregate aggregate,
    required DealerProfile profile,
    Party? supplier,
    Party? customer,
    Truck? truck,
    Driver? driver,
    List<ExpenseLine> directExpenses = const [],
  }) async {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Preview of the saved deal. Printing does not change your records.',
        ),
        duration: Duration(seconds: 2),
      ),
    );
    final pdfService = ref.read(receiptPdfServiceProvider);
    await Printing.layoutPdf(
      onLayout: (format) => pdfService.generateReceiptPdf(
        variant: _currentVariant,
        aggregate: aggregate,
        profile: profile,
        supplier: supplier,
        customer: customer,
        truck: truck,
        driver: driver,
        directExpenses: directExpenses,
        isInternalAuthorized: _isAuthorized,
        pageFormat: format,
      ),
      name: '${aggregate.deal.dealNumber}_${_currentVariant.name}.pdf',
    );
  }

  Future<void> _handleSharePdf({
    required DealAggregate aggregate,
    required DealerProfile profile,
    Party? supplier,
    Party? customer,
    Truck? truck,
    Driver? driver,
    List<ExpenseLine> directExpenses = const [],
  }) async {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Preview of the saved deal. Printing does not change your records.',
        ),
        duration: Duration(seconds: 2),
      ),
    );
    final pdfService = ref.read(receiptPdfServiceProvider);
    final bytes = await pdfService.generateReceiptPdf(
      variant: _currentVariant,
      aggregate: aggregate,
      profile: profile,
      supplier: supplier,
      customer: customer,
      truck: truck,
      driver: driver,
      directExpenses: directExpenses,
      isInternalAuthorized: _isAuthorized,
    );
    await Printing.sharePdf(
      bytes: bytes,
      filename: '${aggregate.deal.dealNumber}_${_currentVariant.name}.pdf',
    );
  }

  @override
  Widget build(BuildContext context) {
    final aggregateAsync = ref.watch(
      dealAggregateStreamProvider(widget.dealId),
    );
    final dealerProfileAsync = ref.watch(dealerProfileProvider);
    final directExpensesAsync = ref.watch(
      dealDirectExpensesStreamProvider(widget.dealId),
    );
    final directExpenses =
        directExpensesAsync.valueOrNull ?? const <ExpenseLine>[];
    final parties = ref.watch(allPartiesStreamProvider).valueOrNull ?? [];
    final trucks = ref.watch(allTrucksStreamProvider).valueOrNull ?? [];
    final drivers = ref.watch(allDriversStreamProvider).valueOrNull ?? [];

    final screenWidth = MediaQuery.sizeOf(context).width;
    final isCompactScreen = screenWidth < 600;

    return ErpContentScaffold(
      backgroundColor: Colors.grey.shade100,
      heading: aggregateAsync.when(
        data: (agg) => Text(
          '${_currentVariant.title} — ${agg?.deal.dealNumber ?? ""}',
          style: TextStyle(
            fontSize: isCompactScreen ? 14.5 : 17,
            fontWeight: FontWeight.w700,
          ),
          overflow: TextOverflow.ellipsis,
        ),
        loading: () => const Text('Loading Document...'),
        error: (_, _) => const Text('Document View'),
      ),
      actions: [
        aggregateAsync.maybeWhen(
          data: (agg) {
            if (agg == null) return const SizedBox.shrink();
            final profile =
                dealerProfileAsync.valueOrNull ??
                DealerProfile(
                  id: '00000000-0000-0000-0000-000000000001',
                  businessName: 'Afridi Coal Traders',
                  createdAt: DateTime.now(),
                  updatedAt: DateTime.now(),
                );
            final supplier = parties.cast<Party?>().firstWhere(
              (p) => p?.id.value == agg.purchase?.supplierPartyId.value,
              orElse: () => null,
            );
            final customer = parties.cast<Party?>().firstWhere(
              (p) => p?.id.value == agg.sale?.customerPartyId.value,
              orElse: () => null,
            );
            final truck = trucks.cast<Truck?>().firstWhere(
              (t) => t?.id.value == agg.purchase?.truckId?.value,
              orElse: () => null,
            );
            final driver = drivers.cast<Driver?>().firstWhere(
              (d) => d?.id.value == agg.purchase?.driverId?.value,
              orElse: () => null,
            );

            if (isCompactScreen) {
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: 'Export PDF',
                    icon: const Icon(
                      LucideIcons.share2,
                      size: 19,
                      color: ErpColors.navy,
                    ),
                    onPressed: () => _handleSharePdf(
                      aggregate: agg,
                      profile: profile,
                      supplier: supplier,
                      customer: customer,
                      truck: truck,
                      driver: driver,
                      directExpenses: directExpenses,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Print Document',
                    icon: const Icon(
                      LucideIcons.printer,
                      size: 19,
                      color: ErpColors.navy,
                    ),
                    onPressed: () => _handlePrintPdf(
                      aggregate: agg,
                      profile: profile,
                      supplier: supplier,
                      customer: customer,
                      truck: truck,
                      driver: driver,
                      directExpenses: directExpenses,
                    ),
                  ),
                  const SizedBox(width: 4),
                ],
              );
            }

            return ErpResponsiveRow(
              children: [
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: ErpColors.navy,
                    side: const BorderSide(color: ErpColors.border),
                  ),
                  onPressed: () => _handleSharePdf(
                    aggregate: agg,
                    profile: profile,
                    supplier: supplier,
                    customer: customer,
                    truck: truck,
                    driver: driver,
                    directExpenses: directExpenses,
                  ),
                  icon: const Icon(LucideIcons.share2, size: 16),
                  label: const Text('Export PDF'),
                ),
                const SizedBox(width: 8),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: ErpColors.navy,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () => _handlePrintPdf(
                    aggregate: agg,
                    profile: profile,
                    supplier: supplier,
                    customer: customer,
                    truck: truck,
                    driver: driver,
                    directExpenses: directExpenses,
                  ),
                  icon: const Icon(LucideIcons.printer, size: 16),
                  label: const Text('Print Document'),
                ),
                const SizedBox(width: 16),
              ],
            );
          },
          orElse: () => const SizedBox.shrink(),
        ),
      ],
      body: aggregateAsync.when(
        data: (aggregate) {
          if (aggregate == null) {
            return const Center(child: Text('Deal not found.'));
          }

          final profile = dealerProfileAsync.valueOrNull;
          final businessName = profile?.businessName.trim().isNotEmpty == true
              ? profile!.businessName
              : 'Afridi Coal Traders';
          final phone = profile?.contactPhone ?? '0300-1234567';
          final address =
              profile?.address ?? 'Main Bypass Road, Quetta, Balochistan';

          final supplier = parties.cast<Party?>().firstWhere(
            (p) => p?.id.value == aggregate.purchase?.supplierPartyId.value,
            orElse: () => null,
          );
          final customer = parties.cast<Party?>().firstWhere(
            (p) => p?.id.value == aggregate.sale?.customerPartyId.value,
            orElse: () => null,
          );
          final truck = trucks.cast<Truck?>().firstWhere(
            (t) => t?.id.value == aggregate.purchase?.truckId?.value,
            orElse: () => null,
          );
          final driver = drivers.cast<Driver?>().firstWhere(
            (d) => d?.id.value == aggregate.purchase?.driverId?.value,
            orElse: () => null,
          );

          final breakdown = DealFinancialBreakdown.fromAggregate(aggregate);

          return SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 860),
                child: Column(
                  children: [
                    // Top Format Selector Chips
                    _FormatSwitcherBar(
                      selectedVariant: _currentVariant,
                      aggregate: aggregate,
                      onSelect: (variant) => _switchVariant(variant, aggregate),
                    ),
                    const SizedBox(height: 20),
                    // Document Render Card
                    _ReceiptDocumentCard(
                      variant: _currentVariant,
                      aggregate: aggregate,
                      breakdown: breakdown,
                      businessName: businessName,
                      businessPhone: phone,
                      businessAddress: address,
                      supplier: supplier,
                      customer: customer,
                      truck: truck,
                      driver: driver,
                      directExpenses: directExpenses,
                    ),
                  ],
                ),
              ),
            ),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(
          child: Text(
            'Error loading document: $err',
            style: const TextStyle(color: ErpColors.error),
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// FORMAT SWITCHER BAR
// =============================================================================
class _FormatSwitcherBar extends StatelessWidget {
  const _FormatSwitcherBar({
    required this.selectedVariant,
    required this.aggregate,
    required this.onSelect,
  });

  final ReceiptVariant selectedVariant;
  final DealAggregate aggregate;
  final ValueChanged<ReceiptVariant> onSelect;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(ErpRadii.control),
        border: Border.all(color: ErpColors.border),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: ReceiptVariant.values.map((variant) {
            final isSelected = selectedVariant == variant;
            final isAvailable = variant.isAvailableFor(aggregate);

            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: ChoiceChip(
                label: Text(variant.title),
                selected: isSelected,
                onSelected: isAvailable ? (_) => onSelect(variant) : null,
                selectedColor: ErpColors.navy,
                labelStyle: TextStyle(
                  color: isSelected
                      ? Colors.white
                      : (isAvailable ? ErpColors.navy : Colors.grey.shade400),
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  fontSize: 13,
                ),
                backgroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(ErpRadii.small),
                  side: BorderSide(
                    color: isSelected ? ErpColors.navy : ErpColors.border,
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }
}

// =============================================================================
// DOCUMENT RENDER CARD (A4 PROPORTIONS)
// =============================================================================
class _ReceiptDocumentCard extends StatelessWidget {
  const _ReceiptDocumentCard({
    required this.variant,
    required this.aggregate,
    required this.breakdown,
    required this.businessName,
    required this.businessPhone,
    required this.businessAddress,
    this.supplier,
    this.customer,
    this.truck,
    this.driver,
    this.directExpenses = const [],
  });

  final ReceiptVariant variant;
  final DealAggregate aggregate;
  final DealFinancialBreakdown breakdown;
  final String businessName;
  final String businessPhone;
  final String businessAddress;
  final Party? supplier;
  final Party? customer;
  final Truck? truck;
  final Driver? driver;
  final List<ExpenseLine> directExpenses;

  @override
  Widget build(BuildContext context) {
    final deal = aggregate.deal;
    final purchase = aggregate.purchase;
    final sale = aggregate.sale;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(ErpRadii.control),
        border: Border.all(color: Colors.grey.shade300),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      padding: const EdgeInsets.all(36),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Confidential Watermark Banner for Combined
          if (variant == ReceiptVariant.combined) ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 12),
              decoration: BoxDecoration(
                color: ErpColors.amberSurface,
                borderRadius: BorderRadius.circular(ErpRadii.small),
                border: Border.all(color: ErpColors.amber),
              ),
              child: const ErpResponsiveRow(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    LucideIcons.shieldAlert,
                    size: 16,
                    color: ErpColors.amber,
                  ),
                  SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      'INTERNAL DEALER RECORD — STRICTLY CONFIDENTIAL — NOT FOR EXTERNAL DISTRIBUTION',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: ErpColors.navy,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
          ],

          // Document Header
          ErpResponsiveRow(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // Business Identity
              Image.asset(
                ErpAssets.companyLogo,
                width: 64,
                height: 64,
                fit: BoxFit.contain,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      businessName,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                        color: ErpColors.navy,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Wholesale Coal Merchant & Commission Agent',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade600,
                      ),
                    ),
                    Text(
                      businessAddress,
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade600,
                      ),
                    ),
                    Text(
                      'Phone: $businessPhone',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              ),
              // Document Badge & Deal Ref
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: ErpColors.navy,
                      borderRadius: BorderRadius.circular(ErpRadii.small),
                    ),
                    child: Text(
                      variant.documentHeading,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Deal Ref: ${deal.dealNumber}',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: ErpColors.navy,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Date: ${_getDocumentDate(purchase, sale)}',
                    style: TextStyle(fontSize: 13, color: Colors.grey.shade700),
                  ),
                ],
              ),
            ],
          ),
          const Divider(height: 36, thickness: 1.5),

          if (variant == ReceiptVariant.purchaseOnly) ...[
            _PartyBlock(
              title: 'SUPPLIER / MINE OPERATOR',
              name: supplier?.archivedAt != null
                  ? '${supplier!.name} (archived)'
                  : (supplier?.name ?? 'Not set'),
              phone: supplier?.phone,
              address: supplier?.address,
              locationLabel: 'Mine Source',
              locationValue: purchase?.mineName ?? '—',
              truckPlate: truck?.isArchived == true
                  ? '${truck!.plateNumber} (archived)'
                  : truck?.plateNumber,
              driverName: driver?.isArchived == true
                  ? '${driver!.name} (archived)'
                  : driver?.name,
            ),
          ] else if (variant == ReceiptVariant.saleOnly) ...[
            _PartyBlock(
              title: 'CUSTOMER / RECEIVING PARTY',
              name: customer?.archivedAt != null
                  ? '${customer!.name} (archived)'
                  : (customer?.name ?? 'Not set'),
              phone: customer?.phone,
              address: customer?.address,
              locationLabel: 'Delivery Mine No.',
              locationValue: sale?.mineNo ?? '—',
              truckPlate: truck?.isArchived == true
                  ? '${truck!.plateNumber} (archived)'
                  : truck?.plateNumber,
              driverName: driver?.isArchived == true
                  ? '${driver!.name} (archived)'
                  : driver?.name,
            ),
          ] else ...[
            // Combined View Parties
            ErpResponsiveRow(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _PartyBlock(
                    title: 'SUPPLIER (INBOUND)',
                    name: supplier?.archivedAt != null
                        ? '${supplier!.name} (archived)'
                        : (supplier?.name ?? 'Not set'),
                    locationLabel: 'Mine Source',
                    locationValue: purchase?.mineName ?? '—',
                    truckPlate: truck?.isArchived == true
                        ? '${truck!.plateNumber} (archived)'
                        : truck?.plateNumber,
                    driverName: driver?.isArchived == true
                        ? '${driver!.name} (archived)'
                        : driver?.name,
                  ),
                ),
                const SizedBox(width: 24),
                Expanded(
                  child: _PartyBlock(
                    title: 'CUSTOMER (OUTBOUND)',
                    name: customer?.archivedAt != null
                        ? '${customer!.name} (archived)'
                        : (customer?.name ?? 'Not set'),
                    locationLabel: 'Mine No.',
                    locationValue: sale?.mineNo ?? '—',
                    truckPlate: truck?.isArchived == true
                        ? '${truck!.plateNumber} (archived)'
                        : truck?.plateNumber,
                    driverName: driver?.isArchived == true
                        ? '${driver!.name} (archived)'
                        : driver?.name,
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 28),

          // Itemized Commodity Table
          Text(
            variant == ReceiptVariant.combined
                ? 'DEAL SETTLEMENT DETAILS'
                : 'PARTICULARS',
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: ErpColors.navy,
            ),
          ),
          const SizedBox(height: 10),
          _buildItemizedTable(purchase, sale),
          const SizedBox(height: 32),

          // Signatures and Legal Disclaimer
          const Divider(height: 24),
          ErpResponsiveRow(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _SignatureBox(label: 'Authorized Dealer Signature'),
              _SignatureBox(
                label: variant == ReceiptVariant.purchaseOnly
                    ? 'Supplier / Representative'
                    : (variant == ReceiptVariant.saleOnly
                          ? 'Customer / Receiver'
                          : 'Audit Verification'),
              ),
            ],
          ),
          const SizedBox(height: 24),
          Center(
            child: Text(
              'Document rendered from immutable deal ${deal.dealNumber}. '
              'Print or export the saved document.',
              style: TextStyle(fontSize: 11, color: Colors.grey.shade500),
            ),
          ),
        ],
      ),
    );
  }

  String _getDocumentDate(dynamic purchase, dynamic sale) {
    if (variant == ReceiptVariant.purchaseOnly && purchase != null) {
      return purchase.purchaseDate.toIsoDate();
    }
    if (variant == ReceiptVariant.saleOnly && sale != null) {
      return sale.saleDate.toIsoDate();
    }
    if (sale != null) return sale.saleDate.toIsoDate();
    if (purchase != null) return purchase.purchaseDate.toIsoDate();
    return DateTime.now().toIso8601String().substring(0, 10);
  }

  Widget _buildItemizedTable(dynamic purchase, dynamic sale) {
    final directExpensesTotal = directExpenses.fold<PkrAmount>(
      const PkrAmount.zero(),
      (sum, e) => sum + e.amount,
    );

    if (variant == ReceiptVariant.purchaseOnly && purchase != null) {
      final rate = RatePerMt.fromPaisa(purchase.ratePaisaPerMt);
      final totalLandedCost = purchase.totalAmount + directExpensesTotal;
      return Table(
        border: TableBorder.all(color: Colors.grey.shade300),
        columnWidths: const {
          0: FlexColumnWidth(1),
          1: FlexColumnWidth(4),
          2: FlexColumnWidth(2),
          3: FlexColumnWidth(2.5),
          4: FlexColumnWidth(3),
        },
        children: [
          _tableHeader([
            '#',
            'Description',
            'Weight MT',
            'Rate / MT',
            'Total Amount',
          ]),
          _tableRow([
            '1',
            'Coal (Inward Purchase)',
            purchase.purchasedWeight.format(),
            rate.format(),
            purchase.totalAmount.format(),
          ]),
          _tableFooter(
            'Purchase Obligation:',
            purchase.totalAmount.format(),
            totalColumns: 5,
          ),
          if (directExpenses.isNotEmpty) ...[
            for (final (index, exp) in directExpenses.indexed)
              _tableRow([
                '${index + 2}',
                'Expense: ${exp.category.displayName}${exp.notes != null && exp.notes!.isNotEmpty ? " (${exp.notes})" : ""}',
                '—',
                '—',
                exp.amount.format(),
              ]),
            _tableFooter(
              'Direct Landed Expenses Total:',
              directExpensesTotal.format(),
              totalColumns: 5,
            ),
            _tableFooter(
              'Total Landed Cost Basis:',
              totalLandedCost.format(),
              totalColumns: 5,
            ),
          ],
        ],
      );
    }

    if (variant == ReceiptVariant.saleOnly && sale != null) {
      final rate = RatePerMt.fromPaisa(sale.ratePaisaPerMt);
      return Table(
        border: TableBorder.all(color: Colors.grey.shade300),
        columnWidths: const {
          0: FlexColumnWidth(1),
          1: FlexColumnWidth(4),
          2: FlexColumnWidth(2),
          3: FlexColumnWidth(2.5),
          4: FlexColumnWidth(3),
        },
        children: [
          _tableHeader([
            '#',
            'Description',
            'Delivered MT',
            'Rate / MT',
            'Total Amount',
          ]),
          _tableRow([
            '1',
            'Coal (Outward Finalized Sale)',
            sale.soldWeight.format(),
            rate.format(),
            sale.totalAmount.format(),
          ]),
          _tableFooter(
            'Total Invoice Billable:',
            sale.totalAmount.format(),
            totalColumns: 5,
          ),
        ],
      );
    }

    // Combined Table
    final totalCostBasis = breakdown.purchaseCost + directExpensesTotal;
    final adjustedGrossProfit = breakdown.saleRevenue != null
        ? breakdown.saleRevenue! - totalCostBasis
        : null;
    final adjustedMarginPercent =
        breakdown.saleRevenue != null && breakdown.saleRevenue!.isPositive
        ? (adjustedGrossProfit!.paisa / breakdown.saleRevenue!.paisa) * 100.0
        : null;

    return Table(
      border: TableBorder.all(color: Colors.grey.shade300),
      columnWidths: const {
        0: FlexColumnWidth(3),
        1: FlexColumnWidth(2),
        2: FlexColumnWidth(2.5),
        3: FlexColumnWidth(3),
      },
      children: [
        _tableHeader([
          'Transaction Leg',
          'Measured MT',
          'Rate / MT',
          'Total (PKR)',
        ]),
        _tableRow([
          'Purchase (Supplier Inbound)',
          breakdown.purchasedWeight.format(),
          breakdown.purchaseRate.format(),
          breakdown.purchaseCost.format(),
        ]),
        _tableRow([
          'Sale (Customer Outbound)',
          breakdown.soldWeight?.format() ?? '—',
          breakdown.saleRate?.format() ?? '—',
          breakdown.saleRevenue?.format() ?? '—',
        ]),
        if (breakdown.hasShortage)
          _tableRow([
            'Transit Shortage Loss',
            '-${breakdown.shortageMt.toStringAsFixed(3)} MT',
            'Attributable',
            '(-${breakdown.weightVarianceKg! < 0 ? -breakdown.weightVarianceKg! : 0} kg)',
          ]),
        if (directExpenses.isNotEmpty) ...[
          for (final exp in directExpenses)
            _tableRow([
              'Expense: ${exp.category.displayName}${exp.notes != null && exp.notes!.isNotEmpty ? " (${exp.notes})" : ""}',
              '—',
              '—',
              exp.amount.format(),
            ]),
          _tableFooter(
            'Total Direct Landed Expenses:',
            directExpensesTotal.format(),
            totalColumns: 4,
          ),
          _tableFooter(
            'Total Landed Cost Basis:',
            totalCostBasis.format(),
            totalColumns: 4,
          ),
        ],
        _tableFooter(
          directExpenses.isNotEmpty
              ? 'Deal Gross Profit (${adjustedMarginPercent?.toStringAsFixed(1) ?? (breakdown.grossProfitMarginPercent?.toStringAsFixed(1) ?? "0")}%):'
              : 'Deal Gross Margin (${breakdown.grossProfitMarginPercent?.toStringAsFixed(1) ?? "0"}%):',
          adjustedGrossProfit?.format() ??
              (breakdown.grossProfit?.format() ?? '—'),
          totalColumns: 4,
        ),
      ],
    );
  }

  TableRow _tableHeader(List<String> headers) {
    return TableRow(
      decoration: BoxDecoration(color: Colors.grey.shade100),
      children: headers
          .map(
            (h) => Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              child: Text(
                h,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                  color: ErpColors.navy,
                ),
              ),
            ),
          )
          .toList(),
    );
  }

  TableRow _tableRow(List<String> cells) {
    return TableRow(
      children: cells
          .map(
            (c) => Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              child: Text(c, style: const TextStyle(fontSize: 12)),
            ),
          )
          .toList(),
    );
  }

  TableRow _tableFooter(String label, String value, {int totalColumns = 5}) {
    final emptyCellsCount = totalColumns - 2;
    return TableRow(
      decoration: BoxDecoration(color: Colors.grey.shade50),
      children: [
        for (int i = 0; i < emptyCellsCount; i++) const SizedBox(),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Text(
            label,
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 12,
              color: ErpColors.navy,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Text(
            value,
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 13,
              color: ErpColors.navy,
            ),
          ),
        ),
      ],
    );
  }
}

// =============================================================================
// SUB-COMPONENTS
// =============================================================================
class _PartyBlock extends StatelessWidget {
  const _PartyBlock({
    required this.title,
    required this.name,
    this.phone,
    this.address,
    this.locationLabel,
    this.locationValue,
    this.truckPlate,
    this.driverName,
  });

  final String title;
  final String name;
  final String? phone;
  final String? address;
  final String? locationLabel;
  final String? locationValue;
  final String? truckPlate;
  final String? driverName;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(ErpRadii.small),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: Colors.grey.shade700,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            name,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: ErpColors.navy,
            ),
          ),
          if (phone != null && phone!.trim().isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              'Contact: $phone',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
            ),
          ],
          if (locationLabel != null && locationValue != null) ...[
            const SizedBox(height: 2),
            Text(
              '$locationLabel: $locationValue',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
            ),
          ],
          if (truckPlate != null || driverName != null) ...[
            const SizedBox(height: 4),
            Text(
              'Transport: ${truckPlate ?? "—"} • Driver: ${driverName ?? "—"}',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
            ),
          ],
        ],
      ),
    );
  }
}

class _SignatureBox extends StatelessWidget {
  const _SignatureBox({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(width: 200, height: 1, color: Colors.grey.shade400),
        const SizedBox(height: 6),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: Colors.grey.shade600,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}
