import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/shell/erp_workspace_route.dart';
import '../../../app/shell/navigation_provider.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/accounting/projections_providers.dart';
import '../../../core/types/business_date.dart';
import '../../deals/ui/deal_detail_screen.dart';
import '../../expenses/ui/add_general_expense_screen.dart';
import '../../payments/ui/make_payment_screen.dart';
import '../../payments/ui/receive_payment_screen.dart';
import '../../purchases/ui/purchase_draft_screen.dart';
import '../../reports/providers/bank_cash_report_providers.dart';
import '../../reports/providers/dispatch_report_providers.dart';
import '../../reports/providers/party_ledger_report_providers.dart';
import '../../reports/providers/purchase_report_providers.dart';
import '../../reports/providers/sales_report_providers.dart';

/// Pre-configured mobile date scope filter presets.
enum MobileDateFilterPreset {
  allTime(label: 'All time'),
  thisMonth(label: 'This Month'),
  last30Days(label: 'Last 30 Days'),
  last90Days(label: 'Last 90 Days');

  const MobileDateFilterPreset({required this.label});
  final String label;

  ({BusinessDate? fromDate, BusinessDate? toDate}) get dates {
    final now = DateTime.now();
    switch (this) {
      case MobileDateFilterPreset.allTime:
        return (fromDate: null, toDate: null);
      case MobileDateFilterPreset.thisMonth:
        return (
          fromDate: BusinessDate(now.year, now.month, 1),
          toDate: BusinessDate(now.year, now.month, now.day),
        );
      case MobileDateFilterPreset.last30Days:
        final from = now.subtract(const Duration(days: 30));
        return (
          fromDate: BusinessDate(from.year, from.month, from.day),
          toDate: BusinessDate(now.year, now.month, now.day),
        );
      case MobileDateFilterPreset.last90Days:
        final from = now.subtract(const Duration(days: 90));
        return (
          fromDate: BusinessDate(from.year, from.month, from.day),
          toDate: BusinessDate(now.year, now.month, now.day),
        );
    }
  }
}

/// Dedicated, high-hierarchy mobile dashboard view for Afridi Coal ERP.
class MobileDashboardView extends ConsumerStatefulWidget {
  const MobileDashboardView({super.key});

  @override
  ConsumerState<MobileDashboardView> createState() =>
      _MobileDashboardViewState();
}

class _MobileDashboardViewState extends ConsumerState<MobileDashboardView> {
  MobileDateFilterPreset _selectedPreset = MobileDateFilterPreset.allTime;
  int _trendMonths = 6;

  void _openNewDeal() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ErpWorkspaceRoute(child: const PurchaseDraftScreen()),
      ),
    );
  }

  void _showDateFilterSheet() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: ErpColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Expanded(
                    child: Text(
                      'Select Reporting Period',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: ErpColors.charcoal,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    icon: const Icon(LucideIcons.x, size: 20),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              for (final preset in MobileDateFilterPreset.values)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    preset == _selectedPreset
                        ? LucideIcons.circleDot
                        : LucideIcons.circle,
                    color: preset == _selectedPreset
                        ? ErpColors.amberDark
                        : ErpColors.muted,
                    size: 20,
                  ),
                  title: Text(
                    preset.label,
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 14.5,
                      fontWeight: preset == _selectedPreset
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: preset == _selectedPreset
                          ? ErpColors.charcoal
                          : ErpColors.slate,
                    ),
                  ),
                  onTap: () {
                    setState(() => _selectedPreset = preset);
                    Navigator.of(ctx).pop();
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dates = _selectedPreset.dates;
    final pnlFilter = PeriodDateFilter(
      fromDate: dates.fromDate,
      toDate: dates.toDate,
    );
    final purchaseFilter = PurchaseReportFilter(
      fromDate: dates.fromDate,
      toDate: dates.toDate,
    );
    final salesFilter = SalesReportFilter(
      fromDate: dates.fromDate,
      toDate: dates.toDate,
    );

    final purchases = ref
        .watch(purchaseReportStreamProvider(purchaseFilter))
        .valueOrNull;
    final sales = ref.watch(salesReportStreamProvider(salesFilter)).valueOrNull;
    final parties = ref
        .watch(allPartiesSummaryStreamProvider(const PartyLedgerReportFilter()))
        .valueOrNull;
    final funds = ref
        .watch(
          dealershipLiquidFundsStreamProvider(const BankCashReportFilter()),
        )
        .valueOrNull;
    final pnl = ref
        .watch(businessProfitAndLossStreamProvider(pnlFilter))
        .valueOrNull;
    final dispatch = ref
        .watch(dispatchReportStreamProvider(const DispatchReportFilter()))
        .valueOrNull;
    final inventory = ref.watch(virtualInventoryProvider).valueOrNull;

    final pendingCount = purchases?.items
        .where((item) => item.isPendingSale)
        .length;

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Section 1: Compact Dashboard Header
          _buildCompactHeader(),
          const SizedBox(height: 14),

          // Section 2: Date Filter & Prominent Action Row
          _buildDateAndActionRow(),
          const SizedBox(height: 18),

          // Section 3: Primary KPI: Trading Profit Card
          _buildTradingProfitCard(pnl, sales, purchases),
          const SizedBox(height: 16),

          // Section 4: Core Financial KPI Grid (2 Columns)
          _buildCoreFinancialGrid(sales, purchases, parties, funds),
          const SizedBox(height: 22),

          // Section 5: Sales & Purchases Trend Card
          _buildTrendCard(purchases?.items, sales?.items),
          const SizedBox(height: 22),

          // Section 6: Operations Overview
          _buildOperationsOverview(inventory, pendingCount, dispatch),
          const SizedBox(height: 22),

          // Section 7: Quick Actions
          _buildQuickActions(),
          const SizedBox(height: 24),

          // Section 8: Recent Coal Deals
          _buildRecentDeals(purchases?.items),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  Widget _buildCompactHeader() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Dashboard',
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.4,
                  color: ErpColors.charcoal,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 2),
              const Text(
                'Business Overview',
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 12.5,
                  color: ErpColors.muted,
                  fontWeight: FontWeight.w500,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: ErpColors.surfaceLow,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: ErpColors.border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: const BoxDecoration(
                  color: ErpColors.success,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 5),
              const Text(
                'Live Local DB',
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  color: ErpColors.slate,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildDateAndActionRow() {
    return Row(
      children: [
        // Date range button
        Expanded(
          child: InkWell(
            onTap: _showDateFilterSheet,
            borderRadius: BorderRadius.circular(10),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
              decoration: BoxDecoration(
                color: ErpColors.surface,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: ErpColors.borderStrong),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x060f172a),
                    blurRadius: 4,
                    offset: Offset(0, 1),
                  ),
                ],
              ),
              child: Row(
                children: [
                  const Icon(
                    LucideIcons.calendar,
                    size: 15,
                    color: ErpColors.muted,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      _selectedPreset.label,
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: ErpColors.charcoal,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Icon(
                    LucideIcons.chevronDown,
                    size: 14,
                    color: ErpColors.muted,
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        // New Deal action button
        ElevatedButton.icon(
          onPressed: _openNewDeal,
          icon: const Icon(LucideIcons.plus, size: 16),
          label: const Text('New Deal'),
          style: ElevatedButton.styleFrom(
            backgroundColor: ErpColors.amber,
            foregroundColor: ErpColors.charcoal,
            elevation: 1,
            shadowColor: ErpColors.amber.withValues(alpha: 0.35),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
            textStyle: const TextStyle(
              fontFamily: 'Inter',
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTradingProfitCard(
    dynamic pnl,
    dynamic sales,
    dynamic purchases,
  ) {
    final profit = pnl?.grossProfit;
    final isNegative = profit != null && profit.isNegative;
    final formattedProfit = profit != null ? profit.formatPkr() : '—';
    final hasData = pnl != null;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xff182236), Color(0xff101726)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: ErpColors.amber.withValues(alpha: 0.35),
          width: 1.2,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x1e0f172a),
            blurRadius: 14,
            offset: Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Row(
                  children: [
                    Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: ErpColors.amber.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(
                        LucideIcons.trendingUp,
                        color: ErpColors.amber,
                        size: 18,
                      ),
                    ),
                    const SizedBox(width: 10),
                    const Flexible(
                      child: Text(
                        'TRADING PROFIT',
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: Color(0xff94a3b8),
                          letterSpacing: 1.2,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              if (hasData)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: isNegative
                        ? ErpColors.error.withValues(alpha: 0.2)
                        : ErpColors.success.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        isNegative
                            ? LucideIcons.trendingDown
                            : LucideIcons.trendingUp,
                        size: 12,
                        color: isNegative
                            ? const Color(0xfff87171)
                            : const Color(0xff34d399),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        isNegative ? 'Loss' : 'Gross Margin',
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: isNegative
                              ? const Color(0xfff87171)
                              : const Color(0xff34d399),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            formattedProfit,
            style: const TextStyle(
              fontFamily: 'Inter',
              fontSize: 28,
              fontWeight: FontWeight.w800,
              color: Colors.white,
              letterSpacing: -0.5,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 12),
          const Divider(color: Color(0xff1e293b), height: 1),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, constraints) {
              final isVeryNarrow = constraints.maxWidth < 280;
              final salesText =
                  'Sales: ${sales?.summary.totalRevenue.formatPkr() ?? "—"}';
              final purchasesText =
                  'Purchases: ${purchases?.summary.totalPurchaseCost.formatPkr() ?? "—"}';
              if (isVeryNarrow) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      salesText,
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 11.5,
                        color: Color(0xffcbd5e1),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      purchasesText,
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 11.5,
                        color: Color(0xff94a3b8),
                      ),
                    ),
                  ],
                );
              }
              return Wrap(
                spacing: 12,
                runSpacing: 4,
                alignment: WrapAlignment.spaceBetween,
                children: [
                  Text(
                    salesText,
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 11.5,
                      color: Color(0xffcbd5e1),
                    ),
                  ),
                  Text(
                    purchasesText,
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 11.5,
                      color: Color(0xff94a3b8),
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildCoreFinancialGrid(
    dynamic sales,
    dynamic purchases,
    dynamic parties,
    dynamic funds,
  ) {
    final List<
      ({
        Color bgColor,
        IconData icon,
        Color iconColor,
        String label,
        String value,
      })
    >
    kpis = [
      (
        label: 'TOTAL SALES',
        value: (sales?.summary.totalRevenue.formatPkr() ?? '—') as String,
        icon: LucideIcons.receipt,
        iconColor: ErpColors.amberDark,
        bgColor: ErpColors.amberSurface,
      ),
      (
        label: 'TOTAL PURCHASES',
        value:
            (purchases?.summary.totalPurchaseCost.formatPkr() ?? '—') as String,
        icon: LucideIcons.shoppingCart,
        iconColor: ErpColors.charcoal,
        bgColor: const Color(0xfff1f5f9),
      ),
      (
        label: 'TOTAL RECEIVABLES',
        value: (parties?.summary.totalReceivables.formatPkr() ?? '—') as String,
        icon: LucideIcons.arrowDownLeft,
        iconColor: ErpColors.success,
        bgColor: ErpColors.successSurface,
      ),
      (
        label: 'TOTAL PAYABLES',
        value: (parties?.summary.totalPayables.formatPkr() ?? '—') as String,
        icon: LucideIcons.arrowUpRight,
        iconColor: ErpColors.error,
        bgColor: ErpColors.errorSurface,
      ),
    ];

    return Column(
      children: [
        Row(
          children: [
            Expanded(child: _kpiCard(kpis[0])),
            const SizedBox(width: 12),
            Expanded(child: _kpiCard(kpis[1])),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(child: _kpiCard(kpis[2])),
            const SizedBox(width: 12),
            Expanded(child: _kpiCard(kpis[3])),
          ],
        ),
        const SizedBox(height: 12),
        // Bank & Cash Balance Card (Full Width)
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: ErpColors.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: ErpColors.borderStrong.withValues(alpha: 0.6),
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0x060f172a),
                blurRadius: 8,
                offset: Offset(0, 2),
              ),
            ],
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final isNarrow = constraints.maxWidth < 320;
              final fundValue =
                  funds?.summary.totalLiquidFunds.formatPkr() ?? '—';
              final fundValueLength = fundValue.length;
              final fundFontSize = fundValueLength > 16 ? 14.0 : 16.5;

              final leftSection = Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: const Color(0xffeff6ff),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      LucideIcons.wallet,
                      color: ErpColors.info,
                      size: 19,
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'BANK & CASH BALANCE',
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: ErpColors.muted,
                            letterSpacing: 0.5,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Liquid Owned Funds',
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 11,
                            color: ErpColors.slate,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ],
              );

              final valueWidget = Text(
                fundValue,
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: fundFontSize,
                  fontWeight: FontWeight.w800,
                  color: ErpColors.charcoal,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              );

              if (isNarrow) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    leftSection,
                    const SizedBox(height: 10),
                    valueWidget,
                  ],
                );
              }

              return Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(child: leftSection),
                  const SizedBox(width: 8),
                  valueWidget,
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _kpiCard(
    ({
      Color bgColor,
      IconData icon,
      Color iconColor,
      String label,
      String value,
    })
    item,
  ) {
    final valueLength = item.value.length;
    final fontSize = valueLength > 16
        ? 13.0
        : valueLength > 12
        ? 14.5
        : 16.5;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: ErpColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: ErpColors.borderStrong.withValues(alpha: 0.6),
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x060f172a),
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  item.label,
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: ErpColors.muted,
                    letterSpacing: 0.4,
                  ),
                  maxLines: 2,
                ),
              ),
              const SizedBox(width: 4),
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: item.bgColor,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(item.icon, color: item.iconColor, size: 15),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            item.value,
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: fontSize,
              fontWeight: FontWeight.w800,
              color: ErpColors.charcoal,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
            maxLines: 2,
          ),
        ],
      ),
    );
  }

  Widget _buildTrendCard(
    List<PurchaseReportItem>? purchases,
    List<SalesReportItem>? sales,
  ) {
    final now = DateTime.now();
    final months = List.generate(
      _trendMonths,
      (i) => DateTime(now.year, now.month - _trendMonths + i + 1),
    );
    final purchaseSeries = List<double>.filled(_trendMonths, 0);
    final salesSeries = List<double>.filled(_trendMonths, 0);

    int index(int year, int month) =>
        months.indexWhere((d) => d.year == year && d.month == month);

    for (final item in purchases ?? <PurchaseReportItem>[]) {
      final i = index(item.purchaseDate.year, item.purchaseDate.month);
      if (i >= 0) purchaseSeries[i] += item.purchaseCost.inRupees;
    }
    for (final item in sales ?? <SalesReportItem>[]) {
      final i = index(item.saleDate.year, item.saleDate.month);
      if (i >= 0) salesSeries[i] += item.revenue.inRupees;
    }

    final hasAnyData =
        purchaseSeries.any((v) => v > 0) || salesSeries.any((v) => v > 0);

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: ErpColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: ErpColors.border),
        boxShadow: const [
          BoxShadow(
            color: Color(0x060f172a),
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Sales & Purchases Trend',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: ErpColors.charcoal,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Sales (amber) • Purchases (charcoal)',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 11,
                        color: ErpColors.muted,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              DropdownButton<int>(
                value: _trendMonths,
                underline: const SizedBox.shrink(),
                icon: const Icon(LucideIcons.chevronDown, size: 16),
                style: const TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: ErpColors.slate,
                ),
                items: const [
                  DropdownMenuItem(value: 6, child: Text('6 Mo')),
                  DropdownMenuItem(value: 12, child: Text('12 Mo')),
                ],
                onChanged: (val) {
                  if (val != null) setState(() => _trendMonths = val);
                },
              ),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 160,
            width: double.infinity,
            child: hasAnyData
                ? CustomPaint(
                    painter: _MobileChartPainter(
                      months: months,
                      sales: salesSeries,
                      purchases: purchaseSeries,
                    ),
                  )
                : const Center(
                    child: Text(
                      'No recorded transaction volume for this period.',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 12,
                        color: ErpColors.muted,
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildOperationsOverview(
    dynamic inventory,
    int? pendingCount,
    dynamic dispatch,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(left: 2),
          child: Text(
            'OPERATIONS OVERVIEW',
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: ErpColors.muted,
              letterSpacing: 0.8,
            ),
          ),
        ),
        const SizedBox(height: 10),
        LayoutBuilder(
          builder: (context, constraints) {
            final isNarrow = constraints.maxWidth < 330;
            if (isNarrow) {
              return Column(
                children: [
                  _operationTile(
                    title: 'Virtual Inventory',
                    value: inventory?.totalWeight.format() ?? '0.000 MT',
                    icon: LucideIcons.package,
                    iconColor: ErpColors.slate,
                    onTap: () => ref
                        .read(navigationProvider.notifier)
                        .select(AppNavDestination.dispatches),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: _operationTile(
                          title: 'Pending Sales',
                          value: '${pendingCount ?? 0}',
                          icon: LucideIcons.clock,
                          iconColor: ErpColors.amberDark,
                          onTap: () => ref
                              .read(navigationProvider.notifier)
                              .select(AppNavDestination.pendingSales),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _operationTile(
                          title: 'Deliveries Done',
                          value: '${dispatch?.summary.deliveredCount ?? 0}',
                          icon: LucideIcons.truck,
                          iconColor: ErpColors.success,
                          onTap: () => ref
                              .read(navigationProvider.notifier)
                              .select(AppNavDestination.dispatches),
                        ),
                      ),
                    ],
                  ),
                ],
              );
            }
            return Row(
              children: [
                Expanded(
                  child: _operationTile(
                    title: 'Virtual Inventory',
                    value: inventory?.totalWeight.format() ?? '0.000 MT',
                    icon: LucideIcons.package,
                    iconColor: ErpColors.slate,
                    onTap: () => ref
                        .read(navigationProvider.notifier)
                        .select(AppNavDestination.dispatches),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _operationTile(
                    title: 'Pending Sales',
                    value: '${pendingCount ?? 0}',
                    icon: LucideIcons.clock,
                    iconColor: ErpColors.amberDark,
                    onTap: () => ref
                        .read(navigationProvider.notifier)
                        .select(AppNavDestination.pendingSales),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _operationTile(
                    title: 'Deliveries Done',
                    value: '${dispatch?.summary.deliveredCount ?? 0}',
                    icon: LucideIcons.truck,
                    iconColor: ErpColors.success,
                    onTap: () => ref
                        .read(navigationProvider.notifier)
                        .select(AppNavDestination.dispatches),
                  ),
                ),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _operationTile({
    required String title,
    required String value,
    required IconData icon,
    required Color iconColor,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
        decoration: BoxDecoration(
          color: ErpColors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: ErpColors.border),
          boxShadow: const [
            BoxShadow(
              color: Color(0x040f172a),
              blurRadius: 4,
              offset: Offset(0, 1),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 16, color: iconColor),
            const SizedBox(height: 8),
            Text(
              value,
              style: const TextStyle(
                fontFamily: 'Inter',
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: ErpColors.charcoal,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 2),
            Text(
              title,
              style: const TextStyle(
                fontFamily: 'Inter',
                fontSize: 10.5,
                color: ErpColors.muted,
                fontWeight: FontWeight.w500,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickActions() {
    final actions = [
      (
        label: 'New Deal',
        icon: LucideIcons.plusCircle,
        color: ErpColors.amber,
        onTap: _openNewDeal,
      ),
      (
        label: 'Receive Pay',
        icon: LucideIcons.arrowDownLeft,
        color: ErpColors.success,
        onTap: () => ReceivePaymentScreen.open(context),
      ),
      (
        label: 'Make Pay',
        icon: LucideIcons.arrowUpRight,
        color: ErpColors.error,
        onTap: () => MakePaymentScreen.open(context),
      ),
      (
        label: 'Add Expense',
        icon: LucideIcons.receipt,
        color: ErpColors.slate,
        onTap: () => AddGeneralExpenseScreen.open(context),
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(left: 2),
          child: Text(
            'QUICK ACTIONS',
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: ErpColors.muted,
              letterSpacing: 0.8,
            ),
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            for (var i = 0; i < actions.length; i++) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(
                child: InkWell(
                  onTap: actions[i].onTap,
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    decoration: BoxDecoration(
                      color: ErpColors.surface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: ErpColors.border),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x040f172a),
                          blurRadius: 4,
                          offset: Offset(0, 1),
                        ),
                      ],
                    ),
                    child: Column(
                      children: [
                        Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color: actions[i].color.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Icon(
                            actions[i].icon,
                            color: actions[i].color,
                            size: 17,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          actions[i].label,
                          style: const TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: ErpColors.charcoal,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }

  Widget _buildRecentDeals(List<PurchaseReportItem>? items) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Expanded(
              child: Text(
                'Recent Coal Deals',
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: ErpColors.charcoal,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 8),
            TextButton.icon(
              onPressed: () => ref
                  .read(navigationProvider.notifier)
                  .select(AppNavDestination.coalDeals),
              icon: const Icon(LucideIcons.arrowRight, size: 14),
              label: const Text('View All'),
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                foregroundColor: ErpColors.amberDark,
                textStyle: const TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (items == null || items.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
            decoration: BoxDecoration(
              color: ErpColors.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: ErpColors.border),
            ),
            child: const Center(
              child: Text(
                'No recorded coal purchases yet. Create a new deal to get started.',
                style: TextStyle(fontSize: 12.5, color: ErpColors.muted),
                textAlign: TextAlign.center,
              ),
            ),
          )
        else
          Column(
            children: [
              for (final deal in items.take(4))
                Card(
                  elevation: 0,
                  margin: const EdgeInsets.only(bottom: 8),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: const BorderSide(color: ErpColors.border),
                  ),
                  child: InkWell(
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => ErpWorkspaceRoute(
                          child: DealDetailScreen(dealId: deal.dealId),
                        ),
                      ),
                    ),
                    borderRadius: BorderRadius.circular(12),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      child: LayoutBuilder(
                        builder: (context, itemConstraints) {
                          final isCompact = itemConstraints.maxWidth < 380;

                          if (isCompact) {
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        deal.dealNumber,
                                        style: const TextStyle(
                                          fontFamily: 'Inter',
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w700,
                                          color: ErpColors.charcoal,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 1.5,
                                      ),
                                      decoration: BoxDecoration(
                                        color: deal.isPendingSale
                                            ? ErpColors.amber.withValues(
                                                alpha: 0.15,
                                              )
                                            : ErpColors.success.withValues(
                                                alpha: 0.15,
                                              ),
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: Text(
                                        deal.isPendingSale
                                            ? 'Sale Pending'
                                            : 'Completed',
                                        style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w700,
                                          color: deal.isPendingSale
                                              ? ErpColors.amberDark
                                              : ErpColors.success,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Supplier: ${deal.supplierName} • ${deal.loadingWeight.format()}',
                                  style: const TextStyle(
                                    fontFamily: 'Inter',
                                    fontSize: 12,
                                    color: ErpColors.muted,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 6),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        deal.purchaseCost.formatPkr(),
                                        style: const TextStyle(
                                          fontFamily: 'Inter',
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w700,
                                          color: ErpColors.charcoal,
                                          fontFeatures: [
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    const Icon(
                                      LucideIcons.chevronRight,
                                      size: 14,
                                      color: ErpColors.muted,
                                    ),
                                  ],
                                ),
                              ],
                            );
                          }

                          return Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Flexible(
                                          child: Text(
                                            deal.dealNumber,
                                            style: const TextStyle(
                                              fontFamily: 'Inter',
                                              fontSize: 13.5,
                                              fontWeight: FontWeight.w700,
                                              color: ErpColors.charcoal,
                                            ),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 6,
                                            vertical: 1.5,
                                          ),
                                          decoration: BoxDecoration(
                                            color: deal.isPendingSale
                                                ? ErpColors.amber.withValues(
                                                    alpha: 0.15,
                                                  )
                                                : ErpColors.success.withValues(
                                                    alpha: 0.15,
                                                  ),
                                            borderRadius: BorderRadius.circular(
                                              4,
                                            ),
                                          ),
                                          child: Text(
                                            deal.isPendingSale
                                                ? 'Sale Pending'
                                                : 'Completed',
                                            style: TextStyle(
                                              fontSize: 10,
                                              fontWeight: FontWeight.w700,
                                              color: deal.isPendingSale
                                                  ? ErpColors.amberDark
                                                  : ErpColors.success,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      'Supplier: ${deal.supplierName} • ${deal.loadingWeight.format()}',
                                      style: const TextStyle(
                                        fontFamily: 'Inter',
                                        fontSize: 12,
                                        color: ErpColors.muted,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    deal.purchaseCost.formatPkr(),
                                    style: const TextStyle(
                                      fontFamily: 'Inter',
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                      color: ErpColors.charcoal,
                                      fontFeatures: [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  const Icon(
                                    LucideIcons.chevronRight,
                                    size: 14,
                                    color: ErpColors.muted,
                                  ),
                                ],
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                  ),
                ),
            ],
          ),
      ],
    );
  }
}

class _MobileChartPainter extends CustomPainter {
  _MobileChartPainter({
    required this.months,
    required this.sales,
    required this.purchases,
  });

  final List<DateTime> months;
  final List<double> sales;
  final List<double> purchases;

  @override
  void paint(Canvas canvas, Size size) {
    final values = [...sales, ...purchases, 0.0];
    final high = math.max(1.0, values.reduce(math.max));
    final low = math.min(0.0, values.reduce(math.min));
    final plot = Rect.fromLTRB(40, 8, size.width - 8, size.height - 24);

    double y(double val) =>
        plot.bottom - (val - low) / (high - low) * plot.height;

    // Grid lines
    for (var i = 0; i <= 3; i++) {
      final val = low + (high - low) * i / 3;
      canvas.drawLine(
        Offset(plot.left, y(val)),
        Offset(plot.right, y(val)),
        Paint()
          ..color = ErpColors.border
          ..strokeWidth = 0.5,
      );
    }

    final count = months.length;
    final step = plot.width / (count - 1 > 0 ? count - 1 : 1);

    const monthNames = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];

    // Draw Month labels
    for (var i = 0; i < count; i++) {
      final x = plot.left + i * step;
      final label = monthNames[months[i].month - 1];
      final tp = TextPainter(
        text: TextSpan(
          text: label,
          style: const TextStyle(
            fontFamily: 'Inter',
            fontSize: 9.5,
            color: ErpColors.muted,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(x - tp.width / 2, plot.bottom + 6));
    }

    // Draw Purchases line (Charcoal)
    final purchasePaint = Paint()
      ..color = ErpColors.slate
      ..strokeWidth = 2.0
      ..style = PaintingStyle.stroke;
    final purchasePath = Path();

    // Draw Sales line (Amber)
    final salesPaint = Paint()
      ..color = ErpColors.amber
      ..strokeWidth = 2.2
      ..style = PaintingStyle.stroke;
    final salesPath = Path();

    for (var i = 0; i < count; i++) {
      final x = plot.left + i * step;
      final py = y(purchases[i]);
      final sy = y(sales[i]);

      if (i == 0) {
        purchasePath.moveTo(x, py);
        salesPath.moveTo(x, sy);
      } else {
        purchasePath.lineTo(x, py);
        salesPath.lineTo(x, sy);
      }

      // Draw dots
      canvas.drawCircle(Offset(x, py), 2.5, Paint()..color = ErpColors.slate);
      canvas.drawCircle(Offset(x, sy), 3, Paint()..color = ErpColors.amber);
    }

    canvas.drawPath(purchasePath, purchasePaint);
    canvas.drawPath(salesPath, salesPaint);
  }

  @override
  bool shouldRepaint(covariant _MobileChartPainter oldDelegate) => true;
}
