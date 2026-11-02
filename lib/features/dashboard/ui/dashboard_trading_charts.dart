import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/erp_components.dart';
import '../../../core/widgets/erp_motion.dart';
import '../../reports/models/purchase_report_models.dart';
import '../../reports/models/sales_report_models.dart';

/// Monthly charts aggregate saved transactions using their distinct business dates.
class DashboardTradingCharts extends StatefulWidget {
  const DashboardTradingCharts({super.key, this.purchases, this.sales});
  final List<PurchaseReportItem>? purchases;
  final List<SalesReportItem>? sales;
  @override
  State<DashboardTradingCharts> createState() => _DashboardTradingChartsState();
}

class _DashboardTradingChartsState extends State<DashboardTradingCharts> {
  int _months = 6;
  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final months = List.generate(
      _months,
      (i) => DateTime(now.year, now.month - _months + i + 1),
    );
    final purchases = List<double>.filled(_months, 0);
    final sales = List<double>.filled(_months, 0);
    final profit = List<double>.filled(_months, 0);
    int index(int year, int month) =>
        months.indexWhere((date) => date.year == year && date.month == month);
    for (final item in widget.purchases ?? <PurchaseReportItem>[]) {
      final i = index(item.purchaseDate.year, item.purchaseDate.month);
      if (i >= 0) purchases[i] += item.purchaseCost.inRupees;
    }
    for (final item in widget.sales ?? <SalesReportItem>[]) {
      final i = index(item.saleDate.year, item.saleDate.month);
      if (i >= 0) {
        sales[i] += item.revenue.inRupees;
        profit[i] +=
            (item.revenue - item.purchaseCost - item.directExpenses).inRupees;
      }
    }
    final ready = widget.purchases != null && widget.sales != null;
    Widget chart(String title, String subtitle, bool line) => Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ErpResponsiveRow(
              breakpoint: 480,
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                const SizedBox(width: 12),
                DropdownButton<int>(
                  value: _months,
                  underline: const SizedBox.shrink(),
                  items: const [
                    DropdownMenuItem(value: 6, child: Text('Last 6 months')),
                    DropdownMenuItem(value: 12, child: Text('Last 12 months')),
                  ],
                  onChanged: (value) => setState(() => _months = value!),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              subtitle,
              style: const TextStyle(color: ErpColors.muted, fontSize: 12),
            ),
            const SizedBox(height: 24),
            SizedBox(
              height: 210,
              width: double.infinity,
              child: ready
                  ? Semantics(
                      label: [
                        for (var i = 0; i < months.length; i++)
                          '${months[i].year}-${months[i].month}: ${line ? 'trading profit ${profit[i].toStringAsFixed(2)}' : 'sales ${sales[i].toStringAsFixed(2)}, purchases ${purchases[i].toStringAsFixed(2)}'} rupees',
                      ].join('; '),
                      child: TweenAnimationBuilder<double>(
                        key: ValueKey('$title-$_months'),
                        tween: Tween(begin: 0, end: 1),
                        duration: ErpMotion.duration(
                          context,
                          ErpMotion.entrance,
                        ),
                        curve: Curves.easeOutCubic,
                        builder: (context, progress, child) => CustomPaint(
                          painter: _TradingChartPainter(
                            months: months,
                            first: line ? profit : sales,
                            second: line ? null : purchases,
                            progress: progress,
                          ),
                        ),
                      ),
                    )
                  : const Center(
                      child: Text('Chart data is loading or unavailable.'),
                    ),
            ),
          ],
        ),
      ),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final left = chart(
          'Sales vs Purchases',
          'Sales in amber · Purchases in charcoal · PKR',
          false,
        );
        final right = chart(
          'Trading Profit Trend',
          'Finalized sale revenue less landed cost · PKR',
          true,
        );
        if (constraints.maxWidth < 760) {
          return Column(children: [left, const SizedBox(height: 16), right]);
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: left),
            const SizedBox(width: 16),
            Expanded(child: right),
          ],
        );
      },
    );
  }
}

class _TradingChartPainter extends CustomPainter {
  _TradingChartPainter({
    required this.months,
    required this.first,
    this.second,
    required this.progress,
  });
  final List<DateTime> months;
  final List<double> first;
  final List<double>? second;
  final double progress;
  @override
  void paint(Canvas canvas, Size size) {
    final values = [...first, ...?second, 0.0];
    final high = math.max(1.0, values.reduce(math.max));
    final low = math.min(0.0, values.reduce(math.min));
    final plot = Rect.fromLTRB(48, 8, size.width - 8, size.height - 28);
    double y(double value) =>
        plot.bottom - (value - low) / (high - low) * plot.height;
    void label(String text, Offset position, {bool centered = false}) {
      final painter = TextPainter(
        text: TextSpan(
          text: text,
          style: const TextStyle(
            fontFamily: 'Inter',
            fontSize: 10,
            color: ErpColors.muted,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      painter.paint(
        canvas,
        position - Offset(centered ? painter.width / 2 : 0, 0),
      );
    }

    String compact(double value) => value.abs() >= 1000000
        ? '${(value / 1000000).toStringAsFixed(1)}m'
        : value.abs() >= 1000
        ? '${(value / 1000).toStringAsFixed(0)}k'
        : value.toStringAsFixed(0);
    for (var i = 0; i <= 4; i++) {
      final value = low + (high - low) * i / 4;
      canvas.drawLine(
        Offset(plot.left, y(value)),
        Offset(plot.right, y(value)),
        Paint()
          ..color = ErpColors.border
          ..strokeWidth = 0.6,
      );
      label(compact(value), Offset(0, y(value) - 6));
    }
    final step = plot.width / first.length;
    const names = [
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
    final line = Path();
    for (var i = 0; i < first.length; i++) {
      final x = plot.left + step * (i + 0.5);
      if (months.length <= 6 || i.isEven) {
        label(
          names[months[i].month - 1],
          Offset(x, plot.bottom + 12),
          centered: true,
        );
      }
      if (second != null) {
        final width = math.min(16.0, step * 0.28);
        for (var j = 0; j < 2; j++) {
          final value = (j == 0 ? first[i] : second![i]) * progress;
          final left = x + (j == 0 ? -width - 2 : 2);
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTRB(
                left,
                math.min(y(value), y(0)),
                left + width,
                math.max(y(value), y(0)),
              ),
              const Radius.circular(3),
            ),
            Paint()..color = j == 0 ? ErpColors.amber : ErpColors.charcoal,
          );
        }
      } else {
        if (i == 0) {
          line.moveTo(x, y(first[i] * progress));
        } else {
          line.lineTo(x, y(first[i] * progress));
        }
        canvas.drawCircle(
          Offset(x, y(first[i] * progress)),
          3,
          Paint()..color = ErpColors.success,
        );
      }
    }
    if (second == null) {
      canvas.drawPath(
        line,
        Paint()
          ..color = ErpColors.success
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _TradingChartPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.first != first ||
      oldDelegate.second != second ||
      oldDelegate.months != months;
}
