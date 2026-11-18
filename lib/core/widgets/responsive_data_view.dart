import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/theme/app_theme.dart';

/// Standardized status badge used across mobile cards and data views.
class CardStatusBadge extends StatelessWidget {
  const CardStatusBadge({
    super.key,
    required this.label,
    required this.color,
    this.backgroundColor,
    this.icon,
    this.fontSize = 11,
  });

  final String label;
  final Color color;
  final Color? backgroundColor;
  final IconData? icon;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final bg = backgroundColor ?? color.withValues(alpha: 0.12);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(ErpRadii.pill),
        border: Border.all(color: color.withValues(alpha: 0.18)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (icon != null) ...[
            Icon(icon, size: fontSize + 1, color: color),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: fontSize,
              fontWeight: FontWeight.w700,
              color: color,
              letterSpacing: 0.3,
            ),
          ),
        ],
      ),
    );
  }
}

/// Standardized label-value pair for expandable card details.
///
/// Adapts gracefully to screen width:
/// - Side-by-side row on standard widths
/// - Vertical stack when constrained (< 280px)
class CardDetailField extends StatelessWidget {
  const CardDetailField({
    super.key,
    required this.label,
    this.value,
    this.valueWidget,
    this.isEmphasized = false,
    this.valueColor,
    this.labelWidth,
  }) : assert(
         value != null || valueWidget != null,
         'Either value or valueWidget must be provided.',
       );

  final String label;
  final String? value;
  final Widget? valueWidget;
  final bool isEmphasized;
  final Color? valueColor;
  final double? labelWidth;

  @override
  Widget build(BuildContext context) {
    final effectiveValueColor =
        valueColor ?? (isEmphasized ? ErpColors.charcoal : ErpColors.charcoal);

    return LayoutBuilder(
      builder: (context, constraints) {
        final contentWidget =
            valueWidget ??
            Text(
              value ?? '—',
              textAlign: constraints.maxWidth < 280
                  ? TextAlign.start
                  : TextAlign.end,
              style: TextStyle(
                fontSize: 13,
                fontWeight: isEmphasized ? FontWeight.w700 : FontWeight.w500,
                color: effectiveValueColor,
              ),
            );

        if (constraints.maxWidth < 280) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: ErpColors.muted,
                  ),
                ),
                const SizedBox(height: 2),
                contentWidget,
              ],
            ),
          );
        }

        final w = labelWidth ?? 125.0;
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: w,
                child: Text(
                  label,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: ErpColors.muted,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: contentWidget,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Standardized action bar for record-level card actions.
class CardActionBar extends StatelessWidget {
  const CardActionBar({
    super.key,
    required this.actions,
    this.alignment = WrapAlignment.end,
  });

  final List<Widget> actions;
  final WrapAlignment alignment;

  @override
  Widget build(BuildContext context) {
    if (actions.isEmpty) return const SizedBox.shrink();
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      alignment: alignment,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: actions,
    );
  }
}

/// A summary chip or badge displayed in the collapsed card header.
class CardSummaryItem {
  const CardSummaryItem({
    required this.label,
    required this.value,
    this.icon,
    this.valueColor,
  });

  final String label;
  final String value;
  final IconData? icon;
  final Color? valueColor;
}

/// Reusable mobile expandable card container matching the Afridi Coal ERP design system.
///
/// Features:
/// - Collapsed state displaying primary identifiers, status, date, and primary amount
/// - Tap to expand/collapse with smooth animated transitions (200-250ms)
/// - Rotating chevron indicator
/// - Expanded state revealing all detailed attributes via [CardDetailField]
/// - Action bar for record-level actions (view, edit, delete, finalize, statements, etc.)
/// - Respects reduced-motion accessibility settings
class ExpandableDataCard extends StatefulWidget {
  const ExpandableDataCard({
    super.key,
    required this.title,
    this.subtitle,
    this.statusBadge,
    this.leadingIcon,
    this.leadingWidget,
    this.primaryAmount,
    this.primaryAmountColor,
    this.summaryItems = const [],
    this.detailFields = const [],
    this.expandedChild,
    this.actions = const [],
    this.initiallyExpanded = false,
    this.onTap,
  });

  /// Primary card heading (e.g. Deal ID, Party Name, Voucher ID)
  final String title;

  /// Secondary subtitle (e.g. Date, Role, Reference)
  final String? subtitle;

  /// Status badge widget (e.g. CardStatusBadge, ErpAnimatedStatusBadge)
  final Widget? statusBadge;

  /// Leading icon (e.g. package, receipt, users, bank)
  final IconData? leadingIcon;

  /// Custom leading widget overriding leadingIcon
  final Widget? leadingWidget;

  /// Prominent primary amount (e.g. PKR amount, net balance)
  final String? primaryAmount;

  /// Color for the primary amount
  final Color? primaryAmountColor;

  /// Summary key-value items shown in the collapsed header
  final List<CardSummaryItem> summaryItems;

  /// Detailed fields revealed upon card expansion
  final List<Widget> detailFields;

  /// Additional custom widget revealed upon expansion (below detailFields)
  final Widget? expandedChild;

  /// Record-level action buttons (e.g. View Deal, Finalize Sale, Delete, Statement)
  final List<Widget> actions;

  /// Whether the card is initially expanded
  final bool initiallyExpanded;

  /// Optional tap handler when tapping title or card header
  final VoidCallback? onTap;

  @override
  State<ExpandableDataCard> createState() => _ExpandableDataCardState();
}

class _ExpandableDataCardState extends State<ExpandableDataCard>
    with SingleTickerProviderStateMixin {
  late bool _isExpanded;
  late AnimationController _controller;
  late Animation<double> _iconTurns;

  @override
  void initState() {
    super.initState();
    _isExpanded = widget.initiallyExpanded;
    _controller = AnimationController(
      duration: const Duration(milliseconds: 220),
      vsync: this,
    );
    _iconTurns = _controller.drive(
      Tween<double>(
        begin: 0.0,
        end: 0.5,
      ).chain(CurveTween(curve: Curves.easeInOutCubic)),
    );
    if (_isExpanded) {
      _controller.value = 1.0;
    }
  }

  @override
  void didUpdateWidget(covariant ExpandableDataCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initiallyExpanded != oldWidget.initiallyExpanded &&
        widget.initiallyExpanded != _isExpanded) {
      _toggle();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _toggle() {
    setState(() {
      _isExpanded = !_isExpanded;
      if (_isExpanded) {
        _controller.forward();
      } else {
        _controller.reverse();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final duration = disableAnimations
        ? Duration.zero
        : const Duration(milliseconds: 220);

    return Card(
      elevation: 1,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(ErpRadii.card),
        side: BorderSide(
          color: _isExpanded
              ? ErpColors.navy.withValues(alpha: 0.3)
              : ErpColors.border,
          width: _isExpanded ? 1.2 : 1.0,
        ),
      ),
      child: LayoutBuilder(
        builder: (context, cardConstraints) {
          final isNarrow = cardConstraints.maxWidth < 460;

          final chevron = RotationTransition(
            turns: _iconTurns,
            child: const Icon(
              LucideIcons.chevronDown,
              size: 18,
              color: ErpColors.slate,
            ),
          );

          final leading = widget.leadingWidget != null
              ? widget.leadingWidget!
              : widget.leadingIcon != null
              ? Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: ErpColors.surfaceLow,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    widget.leadingIcon,
                    size: 18,
                    color: ErpColors.navy,
                  ),
                )
              : null;

          final titleCol = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                widget.title,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: ErpColors.charcoal,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              if (widget.subtitle != null) ...[
                const SizedBox(height: 2),
                Text(
                  widget.subtitle!,
                  style: const TextStyle(fontSize: 12, color: ErpColors.muted),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ],
          );

          final amountWidget = widget.primaryAmount != null
              ? Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: (widget.primaryAmountColor ?? ErpColors.navy)
                        .withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(ErpRadii.pill),
                  ),
                  child: Text(
                    widget.primaryAmount!,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: widget.primaryAmountColor ?? ErpColors.navy,
                    ),
                  ),
                )
              : null;

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header / Tap Area
              InkWell(
                onTap: _toggle,
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (isNarrow) ...[
                        // Narrow header: Leading + Title + Chevron on top row
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            if (leading != null) ...[
                              leading,
                              const SizedBox(width: 10),
                            ],
                            Expanded(child: titleCol),
                            const SizedBox(width: 8),
                            chevron,
                          ],
                        ),
                        // Wrap badges, amounts, and summary items below
                        if (amountWidget != null ||
                            widget.statusBadge != null ||
                            widget.summaryItems.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              ?widget.statusBadge,
                              ?amountWidget,
                              ...widget.summaryItems.map(_buildSummaryItem),
                            ],
                          ),
                        ],
                      ] else ...[
                        // Wide header: Leading + Title + Status + Amount + Chevron
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            if (leading != null) ...[
                              leading,
                              const SizedBox(width: 10),
                            ],
                            Expanded(child: titleCol),
                            if (amountWidget != null) ...[
                              const SizedBox(width: 8),
                              amountWidget,
                            ],
                            if (widget.statusBadge != null) ...[
                              const SizedBox(width: 8),
                              widget.statusBadge!,
                            ],
                            const SizedBox(width: 8),
                            chevron,
                          ],
                        ),
                        if (widget.summaryItems.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 12,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: widget.summaryItems
                                .map(_buildSummaryItem)
                                .toList(),
                          ),
                        ],
                      ],
                    ],
                  ),
                ),
              ),

              // Smoothly Animated Expanded Details
              ClipRect(
                child: AnimatedSize(
                  duration: duration,
                  curve: Curves.easeInOutCubic,
                  alignment: Alignment.topCenter,
                  child: _isExpanded
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Divider(height: 1, color: ErpColors.border),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(
                                14,
                                12,
                                14,
                                14,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  // Detailed key-value pairs
                                  ...widget.detailFields,

                                  // Additional custom expanded widget
                                  if (widget.expandedChild != null) ...[
                                    const SizedBox(height: 8),
                                    widget.expandedChild!,
                                  ],

                                  // Action Bar at bottom
                                  if (widget.actions.isNotEmpty) ...[
                                    const SizedBox(height: 12),
                                    const Divider(
                                      height: 1,
                                      color: ErpColors.border,
                                    ),
                                    const SizedBox(height: 10),
                                    CardActionBar(actions: widget.actions),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        )
                      : const SizedBox.shrink(),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildSummaryItem(CardSummaryItem item) {
    return Text.rich(
      TextSpan(
        children: [
          if (item.icon != null)
            WidgetSpan(
              alignment: PlaceholderAlignment.middle,
              child: Padding(
                padding: const EdgeInsets.only(right: 4),
                child: Icon(item.icon, size: 12, color: ErpColors.muted),
              ),
            ),
          TextSpan(
            text: '${item.label}: ',
            style: const TextStyle(
              fontSize: 11,
              color: ErpColors.muted,
              fontWeight: FontWeight.w500,
            ),
          ),
          TextSpan(
            text: item.value,
            style: TextStyle(
              fontSize: 12,
              color: item.valueColor ?? ErpColors.charcoal,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

/// Responsive data view that automatically selects between desktop table
/// and mobile expandable cards based on available layout width.
///
/// Breakpoints:
/// - Width >= [tableBreakpoint] (default: 900px): Uses desktop table view
/// - Width between [compactBreakpoint] (600px) and [tableBreakpoint]:
///   Uses [compactBuilder] if provided, otherwise falls back to cards
/// - Width < [compactBreakpoint] (default: 600px): Uses expandable mobile cards
class ResponsiveDataView<T> extends StatelessWidget {
  const ResponsiveDataView({
    super.key,
    required this.items,
    required this.tableBuilder,
    required this.cardBuilder,
    this.compactBuilder,
    this.emptyBuilder,
    this.tableBreakpoint = ErpBreakpoints.dataTable,
    this.compactBreakpoint = ErpBreakpoints.compact,
    this.itemSpacing = 10.0,
    this.padding = EdgeInsets.zero,
    this.shrinkWrap = true,
    this.physics = const NeverScrollableScrollPhysics(),
  });

  /// The list of items to render
  final List<T> items;

  /// Builder for desktop screens (width >= tableBreakpoint)
  final Widget Function(BuildContext context, List<T> items) tableBuilder;

  /// Builder for mobile card (width < tableBreakpoint)
  final Widget Function(BuildContext context, T item, int index) cardBuilder;

  /// Optional builder for intermediate tablet/compact widths (600 - 899px)
  final Widget Function(BuildContext context, List<T> items)? compactBuilder;

  /// Builder for empty list state
  final WidgetBuilder? emptyBuilder;

  /// Breakpoint above which tableBuilder is used (default 900px)
  final double tableBreakpoint;

  /// Breakpoint below which cardBuilder is used (default 600px)
  final double compactBreakpoint;

  /// Spacing between cards in mobile view
  final double itemSpacing;

  /// Padding for the card list view
  final EdgeInsetsGeometry padding;

  /// Whether the card ListView shrinkWraps
  final bool shrinkWrap;

  /// Scroll physics for the card ListView
  final ScrollPhysics physics;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty && emptyBuilder != null) {
      return emptyBuilder!(context);
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.hasBoundedWidth
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;

        // Desktop width: full data table
        if (width >= tableBreakpoint) {
          return tableBuilder(context, items);
        }

        // Tablet / compact width: compact view if provided
        if (width >= compactBreakpoint && compactBuilder != null) {
          return compactBuilder!(context, items);
        }

        // Mobile width: expandable cards
        return ListView.separated(
          shrinkWrap: shrinkWrap,
          physics: physics,
          padding: padding,
          itemCount: items.length,
          separatorBuilder: (_, _) => SizedBox(height: itemSpacing),
          itemBuilder: (context, index) {
            return cardBuilder(context, items[index], index);
          },
        );
      },
    );
  }
}
