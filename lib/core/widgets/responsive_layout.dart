import 'package:flutter/material.dart';

import '../../app/theme/app_theme.dart';

/// Standard page container that provides responsive margins, padding,
/// and maximum readable widths across mobile, tablet, and desktop viewports.
class ResponsivePageContainer extends StatelessWidget {
  const ResponsivePageContainer({
    super.key,
    required this.child,
    this.padding,
    this.maxWidth = ErpDimensions.contentMaxWidth,
    this.scrollable = true,
    this.physics,
    this.controller,
  });

  final Widget child;
  final EdgeInsetsGeometry? padding;
  final double maxWidth;
  final bool scrollable;
  final ScrollPhysics? physics;
  final ScrollController? controller;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isMobile = constraints.maxWidth < ErpBreakpoints.compact;
        final defaultPadding = isMobile
            ? const EdgeInsets.all(ErpSpacing.compactPage)
            : const EdgeInsets.all(ErpSpacing.page);

        final content = Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth),
            child: child,
          ),
        );

        if (!scrollable) {
          return Padding(padding: padding ?? defaultPadding, child: content);
        }

        return SingleChildScrollView(
          controller: controller,
          physics: physics ?? const BouncingScrollPhysics(),
          padding: padding ?? defaultPadding,
          child: content,
        );
      },
    );
  }
}

/// Responsive grid for KPI metric cards that adapts columns based on available width
/// and avoids awkward orphan cards by allowing full-width cards or balanced arrangements.
class ResponsiveKpiGrid extends StatelessWidget {
  const ResponsiveKpiGrid({
    super.key,
    required this.children,
    this.spacing = 12.0,
    this.runSpacing = 12.0,
    this.heroIndex = -1,
  });

  /// The KPI card widgets to layout.
  final List<Widget> children;

  /// Horizontal spacing between cards.
  final double spacing;

  /// Vertical spacing between card rows.
  final double runSpacing;

  /// Optional index of a hero card that should always span full width on mobile/tablet.
  final int heroIndex;

  @override
  Widget build(BuildContext context) {
    if (children.isEmpty) return const SizedBox.shrink();

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final isNarrow = width < 360;
        final isMobile = width < ErpBreakpoints.compact;
        final isTablet =
            width >= ErpBreakpoints.compact && width < ErpBreakpoints.desktop;

        // On very narrow screens (<360px), stack all cards full width for readability
        if (isNarrow) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < children.length; i++) ...[
                if (i > 0) SizedBox(height: runSpacing),
                children[i],
              ],
            ],
          );
        }

        // On standard mobile (360 - 599px):
        // If 3 cards: card at heroIndex (or first) can span full width, remaining 2 share a row.
        // If 4 cards: 2x2 grid.
        // If 1 or 2 cards: adapt accordingly.
        if (isMobile) {
          if (children.length == 3) {
            final hero = heroIndex >= 0 && heroIndex < 3 ? heroIndex : 0;
            final others = [
              for (var i = 0; i < 3; i++)
                if (i != hero) children[i],
            ];
            final halfWidth = (width - spacing) / 2;

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                children[hero],
                SizedBox(height: runSpacing),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(width: halfWidth, child: others[0]),
                    SizedBox(width: spacing),
                    SizedBox(width: halfWidth, child: others[1]),
                  ],
                ),
              ],
            );
          }

          final cols = 2;
          final itemWidth = (width - spacing) / cols;
          return Wrap(
            spacing: spacing,
            runSpacing: runSpacing,
            children: [
              for (final child in children)
                SizedBox(width: itemWidth, child: child),
            ],
          );
        }

        // On tablet (600 - 899px):
        final cols = (children.length >= 4)
            ? (isTablet ? 2 : 4)
            : children.length.clamp(1, 3);
        final itemWidth = (width - (cols - 1) * spacing) / cols;
        return Wrap(
          spacing: spacing,
          runSpacing: runSpacing,
          children: [
            for (final child in children)
              SizedBox(width: itemWidth, child: child),
          ],
        );
      },
    );
  }
}

/// Action group that renders buttons horizontally on wide viewports
/// and smoothly wraps or stacks on narrow mobile screens without clipping or overflow.
class ResponsiveActionGroup extends StatelessWidget {
  const ResponsiveActionGroup({
    super.key,
    required this.actions,
    this.spacing = 8.0,
    this.runSpacing = 8.0,
    this.alignment = WrapAlignment.end,
    this.crossAxisAlignment = WrapCrossAlignment.center,
  });

  final List<Widget> actions;
  final double spacing;
  final double runSpacing;
  final WrapAlignment alignment;
  final WrapCrossAlignment crossAxisAlignment;

  @override
  Widget build(BuildContext context) {
    if (actions.isEmpty) return const SizedBox.shrink();

    return LayoutBuilder(
      builder: (context, constraints) {
        return Wrap(
          spacing: spacing,
          runSpacing: runSpacing,
          alignment: alignment,
          crossAxisAlignment: crossAxisAlignment,
          children: actions,
        );
      },
    );
  }
}

/// Structured form section with a modern clean heading, optional description,
/// and responsive children that stack on mobile and span cleanly.
class ResponsiveFormSection extends StatelessWidget {
  const ResponsiveFormSection({
    super.key,
    required this.title,
    this.subtitle,
    required this.children,
    this.icon,
    this.trailing,
    this.initiallyExpanded = true,
    this.isCollapsible = false,
  });

  final String title;
  final String? subtitle;
  final List<Widget> children;
  final IconData? icon;
  final Widget? trailing;
  final bool initiallyExpanded;
  final bool isCollapsible;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: ErpColors.surface,
        borderRadius: BorderRadius.circular(ErpRadii.card),
        border: Border.all(color: ErpColors.border),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              if (icon != null) ...[
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: ErpColors.surfaceLow,
                    borderRadius: BorderRadius.circular(ErpRadii.small),
                  ),
                  child: Icon(icon, size: 16, color: ErpColors.navy),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: ErpColors.charcoal,
                      ),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle!,
                        style: const TextStyle(
                          fontSize: 12,
                          color: ErpColors.muted,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (trailing != null) ...[const SizedBox(width: 8), trailing!],
            ],
          ),
          const SizedBox(height: 14),
          const Divider(height: 1, color: ErpColors.border),
          const SizedBox(height: 14),
          ...children,
        ],
      ),
    );
  }
}

/// Responsive label-value row for cards and summaries.
/// Displays label on the left and value on the right, stacking vertically on narrow widths (<280px).
class ResponsiveInfoRow extends StatelessWidget {
  const ResponsiveInfoRow({
    super.key,
    required this.label,
    required this.value,
    this.valueColor,
    this.isEmphasized = false,
    this.labelWidth,
  });

  final String label;
  final Widget value;
  final Color? valueColor;
  final bool isEmphasized;
  final double? labelWidth;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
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
                value,
              ],
            ),
          );
        }

        final w = labelWidth ?? 120.0;
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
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
                child: Align(alignment: Alignment.centerRight, child: value),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Responsive filter bar supporting chips, tabs, search, or date pickers
/// with intentional scrolling on narrow viewports without clipping.
class ResponsiveFilterBar extends StatelessWidget {
  const ResponsiveFilterBar({
    super.key,
    required this.filters,
    this.searchField,
    this.trailing,
    this.spacing = 8.0,
  });

  final List<Widget> filters;
  final Widget? searchField;
  final Widget? trailing;
  final double spacing;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isMobile = constraints.maxWidth < ErpBreakpoints.compact;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (searchField != null) ...[
              searchField!,
              SizedBox(height: spacing),
            ],
            if (filters.isNotEmpty)
              isMobile
                  ? SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      physics: const BouncingScrollPhysics(),
                      child: Row(
                        children: [
                          for (var i = 0; i < filters.length; i++) ...[
                            if (i > 0) SizedBox(width: spacing),
                            filters[i],
                          ],
                          if (trailing != null) ...[
                            SizedBox(width: spacing),
                            trailing!,
                          ],
                        ],
                      ),
                    )
                  : Wrap(
                      spacing: spacing,
                      runSpacing: spacing,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [...filters, ?trailing],
                    ),
          ],
        );
      },
    );
  }
}

/// Compact mobile page or section header replacing oversized headings.
class MobileSectionHeader extends StatelessWidget {
  const MobileSectionHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.action,
    this.badge,
  });

  final String title;
  final String? subtitle;
  final Widget? action;
  final Widget? badge;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isNarrow = constraints.maxWidth < 440;

        final titleCol = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: ErpColors.charcoal,
                      letterSpacing: -0.3,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (badge != null) ...[const SizedBox(width: 8), badge!],
              ],
            ),
            if (subtitle != null && subtitle!.isNotEmpty) ...[
              const SizedBox(height: 2),
              Text(
                subtitle!,
                style: const TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 12.5,
                  color: ErpColors.muted,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ],
        );

        if (action == null) return titleCol;

        if (isNarrow) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [titleCol, const SizedBox(height: 10), action!],
          );
        }

        return Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(child: titleCol),
            const SizedBox(width: 12),
            action!,
          ],
        );
      },
    );
  }
}

/// Floating or bottom-aligned action footer for forms that respects
/// system keyboard insets and bottom safe areas without covering content or overflowing.
class MobileActionFooter extends StatelessWidget {
  const MobileActionFooter({
    super.key,
    required this.children,
    this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
    this.backgroundColor,
  });

  final List<Widget> children;
  final EdgeInsetsGeometry padding;
  final Color? backgroundColor;

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final safeBottom = MediaQuery.paddingOf(context).bottom;

    return Container(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 12,
        bottom: bottomInset > 0 ? bottomInset + 8 : safeBottom + 12,
      ),
      decoration: BoxDecoration(
        color: backgroundColor ?? ErpColors.surface,
        border: const Border(
          top: BorderSide(color: ErpColors.border, width: 1.0),
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0a0f172a),
            blurRadius: 8,
            offset: Offset(0, -2),
          ),
        ],
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          return Wrap(
            spacing: 12,
            runSpacing: 8,
            alignment: WrapAlignment.end,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: children,
          );
        },
      ),
    );
  }
}
