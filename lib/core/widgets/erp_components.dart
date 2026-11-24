import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/theme/app_theme.dart';
import 'erp_motion.dart';
import 'responsive_data_view.dart';

export 'erp_toast.dart';
export 'responsive_data_view.dart';
export 'responsive_layout.dart';
export 'erp_selectors.dart';

/// Keeps the desktop row, but lets its contents wrap at narrow field-terminal widths.
/// Flex children are unwrapped only in the wrapping layout, where horizontal flex
/// constraints are not meaningful. Long text still receives a finite width.
class ErpResponsiveRow extends StatelessWidget {
  const ErpResponsiveRow({
    super.key,
    required this.children,
    this.mainAxisAlignment = MainAxisAlignment.start,
    this.crossAxisAlignment = CrossAxisAlignment.center,
    this.mainAxisSize = MainAxisSize.max,
    this.textDirection,
    this.verticalDirection = VerticalDirection.down,
    this.textBaseline,
    this.breakpoint,
  });
  final List<Widget> children;
  final MainAxisAlignment mainAxisAlignment;
  final CrossAxisAlignment crossAxisAlignment;
  final MainAxisSize mainAxisSize;
  final TextDirection? textDirection;
  final VerticalDirection verticalDirection;
  final TextBaseline? textBaseline;
  final double? breakpoint;
  @override
  Widget build(BuildContext context) {
    // AlertDialog measures its title/content intrinsically before assigning width.
    // Keep a regular flex there so intrinsic measurement does not invoke a builder.
    if (context.findAncestorWidgetOfExactType<AlertDialog>() != null) {
      return Row(
        mainAxisAlignment: mainAxisAlignment,
        crossAxisAlignment: crossAxisAlignment,
        mainAxisSize: mainAxisSize,
        children: [
          for (final child in children)
            child is Text ? Flexible(child: child) : child,
        ],
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final rowBreakpoint =
            breakpoint ??
            (children
                        .where(
                          (child) => child is! SizedBox && child is! Spacer,
                        )
                        .length >=
                    5
                ? 1200
                : 1000);
        if (!constraints.hasBoundedWidth ||
            constraints.maxWidth >= rowBreakpoint) {
          return Row(
            mainAxisAlignment: mainAxisAlignment,
            crossAxisAlignment: crossAxisAlignment,
            mainAxisSize: mainAxisSize,
            textDirection: textDirection,
            verticalDirection: verticalDirection,
            textBaseline: textBaseline,
            children: children,
          );
        }
        return SizedBox(
          width: mainAxisSize == MainAxisSize.max ? constraints.maxWidth : null,
          child: Wrap(
            textDirection: textDirection,
            verticalDirection: verticalDirection,
            spacing: 8,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            alignment: mainAxisAlignment == MainAxisAlignment.end
                ? WrapAlignment.end
                : mainAxisAlignment == MainAxisAlignment.center
                ? WrapAlignment.center
                : WrapAlignment.start,
            children: [
              for (final child in children)
                if (child is! Spacer)
                  ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: constraints.maxWidth),
                    child: child is Flexible ? child.child : child,
                  ),
            ],
          ),
        );
      },
    );
  }
}

/// Shared Stitch page hierarchy; actions wrap below the heading on small screens.
class ErpPageHeader extends StatelessWidget {
  const ErpPageHeader({
    super.key,
    required this.title,
    required this.subtitle,
    this.breadcrumb,
    this.actions = const [],
  });
  final String title;
  final String subtitle;
  final String? breadcrumb;
  final List<Widget> actions;
  @override
  Widget build(BuildContext context) {
    final heading = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (breadcrumb != null) ...[
          Text(breadcrumb!, style: ErpTypography.eyebrow),
          const SizedBox(height: 8),
        ],
        Text(title, style: ErpTypography.pageTitle),
        const SizedBox(height: 6),
        Text(subtitle, style: Theme.of(context).textTheme.bodyMedium),
      ],
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final buttons = Wrap(spacing: 8, runSpacing: 8, children: actions);
        if (constraints.maxWidth < 760 || actions.isEmpty) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              heading,
              if (actions.isNotEmpty) ...[const SizedBox(height: 16), buttons],
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: heading),
            const SizedBox(width: 20),
            buttons,
          ],
        );
      },
    );
  }
}

class ErpInfoBanner extends StatelessWidget {
  const ErpInfoBanner(this.message, {super.key});
  final String message;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: ErpColors.surfaceLow,
      borderRadius: BorderRadius.circular(ErpRadii.card),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(LucideIcons.info, size: 18, color: ErpColors.muted),
        const SizedBox(width: 12),
        Expanded(
          child: Text(message, style: Theme.of(context).textTheme.bodyMedium),
        ),
      ],
    ),
  );
}

class ErpMetric {
  const ErpMetric(
    this.label,
    this.value,
    this.icon, {
    this.color = ErpColors.charcoal,
    this.subtitle,
  });
  final String label;
  final String? value;
  final IconData icon;
  final Color color;
  final String? subtitle;
}

class ErpMetricCard extends StatelessWidget {
  const ErpMetricCard({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    this.color = ErpColors.charcoal,
    this.subtitle,
    this.compact = false,
  });

  final String label;
  final String? value;
  final IconData icon;
  final Color color;
  final String? subtitle;
  final bool compact;

  double _calculateFontSize(String? text, bool isCompact) {
    if (text == null) return isCompact ? 16 : 24;
    if (text.length > 15) return isCompact ? 13 : 17;
    if (text.length > 11) return isCompact ? 14 : 19;
    return isCompact ? 16 : 24;
  }

  @override
  Widget build(BuildContext context) {
    final effectiveFontSize = _calculateFontSize(value, compact);

    return Semantics(
      label:
          '$label: ${value ?? 'None'}${subtitle != null ? ', $subtitle' : ''}',
      child: ErpHoverCard(
        child: Container(
          decoration: BoxDecoration(
            color: ErpColors.surface,
            borderRadius: BorderRadius.circular(ErpRadii.card),
            border: Border.all(
              color: ErpColors.borderStrong.withValues(alpha: 0.65),
              width: 1.0,
            ),
            boxShadow: ErpShadows.subtle,
          ),
          child: Padding(
            padding: EdgeInsets.all(compact ? 12 : 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        label,
                        style: TextStyle(
                          color: ErpColors.muted,
                          fontSize: compact ? 10 : 12,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.7,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: EdgeInsets.all(compact ? 7 : 10),
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.07),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: color.withValues(alpha: 0.14),
                          width: 1.0,
                        ),
                      ),
                      child: Icon(icon, color: color, size: compact ? 16 : 20),
                    ),
                  ],
                ),
                SizedBox(height: compact ? 8 : 14),
                ErpAnimatedValue(
                  value,
                  style: TextStyle(
                    color: color,
                    fontSize: effectiveFontSize,
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                if (subtitle != null && subtitle!.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    subtitle!,
                    style: TextStyle(
                      fontSize: compact ? 10 : 11,
                      color: ErpColors.muted,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class ErpMetricGrid extends StatelessWidget {
  const ErpMetricGrid({
    super.key,
    required this.metrics,
    this.columns,
    this.dense = false,
  });
  final List<ErpMetric> metrics;
  final int? columns;
  final bool dense;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final isCompact = constraints.maxWidth < 600;
      final isDesktop = constraints.maxWidth >= 900;
      final spacing = dense || isCompact ? 12.0 : 16.0;

      final count =
          columns ??
          (isCompact
              ? 2
              : isDesktop
              ? metrics.length.clamp(1, 4)
              : 2);
      final width = (constraints.maxWidth - (count - 1) * spacing) / count;
      return Wrap(
        spacing: spacing,
        runSpacing: spacing,
        children: [
          for (final (i, metric) in metrics.indexed)
            SizedBox(
              width: width,
              child: ErpEntrance(
                index: i,
                child: ErpMetricCard(
                  label: metric.label,
                  value: metric.value,
                  icon: metric.icon,
                  color: metric.color,
                  subtitle: metric.subtitle,
                  compact: dense || isCompact,
                ),
              ),
            ),
        ],
      );
    },
  );
}

/// Compact, visually balanced empty state replacing oversized blank placeholders.
class ErpEmptyState extends StatelessWidget {
  const ErpEmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.action,
    this.compact = false,
  });

  final IconData icon;
  final String title;
  final String message;
  final Widget? action;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(
        horizontal: 20,
        vertical: compact ? 24 : 32,
      ),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: ErpColors.surface,
        borderRadius: BorderRadius.circular(ErpRadii.control),
        border: Border.all(color: ErpColors.border),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: const BoxDecoration(
              color: ErpColors.surfaceLow,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: compact ? 26 : 32, color: ErpColors.muted),
          ),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: 'Inter',
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: ErpColors.charcoal,
            ),
          ),
          const SizedBox(height: 6),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 380),
            child: Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: 'Inter',
                fontSize: 13,
                color: ErpColors.muted,
                height: 1.4,
              ),
            ),
          ),
          if (action != null) ...[const SizedBox(height: 16), action!],
        ],
      ),
    );
  }
}

/// Shared premium surface for cards, form groups, summaries, and report blocks.
/// It keeps elevation restrained and uses the established brand palette only.
class ErpSurface extends StatelessWidget {
  const ErpSurface({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(ErpSpacing.lg),
    this.featured = false,
    this.onTap,
    this.semanticLabel,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final bool featured;
  final VoidCallback? onTap;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final radius = featured ? ErpRadii.featured : ErpRadii.card;
    final content = Ink(
      padding: padding,
      decoration: BoxDecoration(
        color: ErpColors.surface,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: ErpColors.border),
        boxShadow: featured ? ErpShadows.elevated : ErpShadows.subtle,
      ),
      child: child,
    );

    return Semantics(
      container: true,
      label: semanticLabel,
      button: onTap != null,
      excludeSemantics: semanticLabel != null,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(radius),
        clipBehavior: Clip.antiAlias,
        child: onTap == null
            ? content
            : InkWell(
                onTap: onTap,
                borderRadius: BorderRadius.circular(radius),
                child: content,
              ),
      ),
    );
  }
}

class ErpSectionHeader extends StatelessWidget {
  const ErpSectionHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.icon,
    this.trailing,
  });

  final String title;
  final String? subtitle;
  final IconData? icon;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      if (icon != null) ...[
        Container(
          width: ErpDimensions.compactControlHeight,
          height: ErpDimensions.compactControlHeight,
          decoration: BoxDecoration(
            color: ErpColors.amberSurface,
            borderRadius: BorderRadius.circular(ErpRadii.control),
          ),
          child: Icon(icon, color: ErpColors.amberDark, size: 20),
        ),
        const SizedBox(width: ErpSpacing.md),
      ],
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleLarge),
            if (subtitle != null && subtitle!.isNotEmpty) ...[
              const SizedBox(height: ErpSpacing.xs),
              Text(subtitle!, style: Theme.of(context).textTheme.bodySmall),
            ],
          ],
        ),
      ),
      if (trailing != null) ...[
        const SizedBox(width: ErpSpacing.md),
        trailing!,
      ],
    ],
  );
}

class ErpLoadingState extends StatelessWidget {
  const ErpLoadingState({
    super.key,
    this.label = 'Loading records…',
    this.compact = false,
  });

  final String label;
  final bool compact;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    label: label,
    child: ErpSurface(
      padding: EdgeInsets.all(compact ? ErpSpacing.lg : ErpSpacing.xl),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const SizedBox.square(
            dimension: 22,
            child: CircularProgressIndicator(strokeWidth: 2.4),
          ),
          const SizedBox(width: ErpSpacing.md),
          Flexible(child: Text(label)),
        ],
      ),
    ),
  );
}

class ErpErrorState extends StatelessWidget {
  const ErpErrorState({
    super.key,
    required this.message,
    this.title = 'Unable to load this view',
    this.onRetry,
  });

  final String title;
  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Container(
      width: double.infinity,
      padding: const EdgeInsets.all(ErpSpacing.xl),
      decoration: BoxDecoration(
        color: ErpColors.errorSurface,
        borderRadius: BorderRadius.circular(ErpRadii.card),
        border: Border.all(color: ErpColors.error.withValues(alpha: .24)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(LucideIcons.circleAlert, color: ErpColors.error, size: 28),
          const SizedBox(height: ErpSpacing.sm),
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: ErpSpacing.xs),
          Text(
            message,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
          if (onRetry != null) ...[
            const SizedBox(height: ErpSpacing.lg),
            OutlinedButton.icon(
              onPressed: onRetry,
              icon: const Icon(LucideIcons.refreshCw),
              label: const Text('Try again'),
            ),
          ],
        ],
      ),
    ),
  );
}

class ErpSectionGrid extends StatelessWidget {
  const ErpSectionGrid({super.key, required this.children});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final count = constraints.maxWidth >= 1000 ? 2 : 1;
      final width = (constraints.maxWidth - (count - 1) * 24) / count;
      return Wrap(
        spacing: 24,
        runSpacing: 24,
        children: [
          for (final child in children) SizedBox(width: width, child: child),
        ],
      );
    },
  );
}

class ErpResponsiveTile extends StatelessWidget {
  const ErpResponsiveTile({
    super.key,
    this.leading,
    this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.contentPadding,
  });
  final Widget? leading;
  final Widget? title;
  final Widget? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry? contentPadding;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      if (constraints.maxWidth >= 600) {
        return ListTile(
          leading: leading,
          title: title,
          subtitle: subtitle,
          trailing: trailing,
          onTap: onTap,
          contentPadding: contentPadding,
        );
      }
      return InkWell(
        onTap: onTap,
        child: Padding(
          padding: contentPadding ?? const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (leading != null) ...[leading!, const SizedBox(width: 12)],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ?title,
                        if (subtitle != null) ...[
                          const SizedBox(height: 6),
                          DefaultTextStyle.merge(
                            style: const TextStyle(
                              color: ErpColors.muted,
                              fontSize: 13,
                            ),
                            child: subtitle!,
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
              if (trailing != null) ...[const SizedBox(height: 16), trailing!],
            ],
          ),
        ),
      );
    },
  );
}

/// Dense desktop ledger, with horizontal scrolling rather than clipped cells.
class ErpDataGrid extends StatefulWidget {
  const ErpDataGrid({
    super.key,
    required this.columns,
    required this.rows,
    this.numericColumns = const {},
    this.minWidth = 820,
  });
  final List<String> columns;
  final List<List<Widget>> rows;
  final Set<int> numericColumns;
  final double minWidth;
  @override
  State<ErpDataGrid> createState() => _ErpDataGridState();
}

class _ErpDataGridState extends State<ErpDataGrid> {
  final _scrollController = ScrollController();
  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Card(
    clipBehavior: Clip.antiAlias,
    child: LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 900) {
          return ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            padding: const EdgeInsets.symmetric(vertical: 6),
            itemCount: widget.rows.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (context, rowIndex) {
              final row = widget.rows[rowIndex];
              String title = 'Record #${rowIndex + 1}';
              Widget? leadingWidget;
              if (row.isNotEmpty) {
                final c0 = row.first;
                if (c0 is Text && c0.data != null && c0.data!.isNotEmpty) {
                  title = c0.data!;
                } else if (c0 is TextButton && c0.child is Text) {
                  title = (c0.child as Text).data ?? 'Record';
                  leadingWidget = c0;
                } else {
                  leadingWidget = c0;
                }
              }

              String? subtitle;
              if (row.length > 1 &&
                  row[1] is Text &&
                  (row[1] as Text).data != null) {
                final colName = widget.columns.length > 1
                    ? widget.columns[1]
                    : 'Field';
                subtitle = '$colName: ${(row[1] as Text).data}';
              }

              final detailWidgets = <Widget>[];
              final actions = <Widget>[];

              for (var column = 1; column < row.length; column++) {
                final cell = row[column];
                final colName = column < widget.columns.length
                    ? widget.columns[column]
                    : 'Field $column';

                if (cell is TextButton ||
                    cell is ElevatedButton ||
                    cell is OutlinedButton ||
                    cell is IconButton) {
                  actions.add(cell);
                } else {
                  detailWidgets.add(
                    CardDetailField(label: colName, valueWidget: cell),
                  );
                }
              }

              return ExpandableDataCard(
                title: title,
                subtitle: subtitle,
                leadingWidget:
                    leadingWidget != null && leadingWidget is! TextButton
                    ? leadingWidget
                    : null,
                detailFields: detailWidgets,
                actions: actions,
              );
            },
          );
        }
        return Scrollbar(
          controller: _scrollController,
          thumbVisibility: true,
          child: SingleChildScrollView(
            controller: _scrollController,
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.only(bottom: 12),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minWidth: constraints.maxWidth > widget.minWidth
                    ? constraints.maxWidth
                    : widget.minWidth,
              ),
              child: DataTable(
                columns: [
                  for (var i = 0; i < widget.columns.length; i++)
                    DataColumn(
                      label: Text(widget.columns[i].toUpperCase()),
                      numeric: widget.numericColumns.contains(i),
                    ),
                ],
                rows: [
                  for (final row in widget.rows)
                    DataRow(
                      color: WidgetStateProperty.resolveWith(
                        (states) => states.contains(WidgetState.hovered)
                            ? ErpColors.amber.withValues(alpha: .055)
                            : null,
                      ),
                      cells: [for (final cell in row) DataCell(cell)],
                    ),
                ],
              ),
            ),
          ),
        );
      },
    ),
  );
}

/// Consistent lightweight surface for editing and creation forms.
///
/// Presentation only: callers own their controllers, validators and submissions.
class ErpFormSurface extends StatelessWidget {
  const ErpFormSurface({
    super.key,
    required this.title,
    required this.child,
    this.description,
    this.icon,
    this.actions,
    this.maxWidth = ErpDimensions.formMaxWidth,
  });

  final String title;
  final String? description;
  final IconData? icon;
  final Widget child;
  final Widget? actions;
  final double maxWidth;

  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: Card(
        child: Padding(
          padding: EdgeInsets.all(
            MediaQuery.sizeOf(context).width < 600 ? 16 : 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  if (icon != null) ...[
                    Container(
                      height: 40,
                      width: 40,
                      decoration: BoxDecoration(
                        color: ErpColors.amberSurface,
                        borderRadius: BorderRadius.circular(ErpRadii.control),
                      ),
                      child: Icon(icon, color: ErpColors.amberDark, size: 20),
                    ),
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    child: Text(
                      title,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                ],
              ),
              if (description != null) ...[
                const SizedBox(height: 8),
                Text(
                  description!,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
              const SizedBox(height: 24),
              child,
              if (actions != null) ...[
                const SizedBox(height: 24),
                const Divider(),
                const SizedBox(height: 16),
                actions!,
              ],
            ],
          ),
        ),
      ),
    ),
  );
}

/// Responsive field arrangement: two columns on desktop, stacked on phones.
class ErpFormFieldRow extends StatelessWidget {
  const ErpFormFieldRow({
    super.key,
    required this.children,
    this.spacing = ErpSpacing.lg,
  }) : assert(children.length > 0);

  final List<Widget> children;
  final double spacing;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      if (constraints.maxWidth < 600 || !constraints.hasBoundedWidth) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0) SizedBox(height: spacing),
              children[i],
            ],
          ],
        );
      }
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) SizedBox(width: spacing),
            Expanded(child: children[i]),
          ],
        ],
      );
    },
  );
}

/// Reusable, accessible form actions; the parent decides how to submit.
class ErpFormActions extends StatelessWidget {
  const ErpFormActions({
    super.key,
    required this.onCancel,
    required this.onSubmit,
    this.submitLabel = 'Save',
    this.isSubmitting = false,
  });

  final VoidCallback? onCancel;
  final VoidCallback? onSubmit;
  final String submitLabel;
  final bool isSubmitting;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final cancel = OutlinedButton(
        onPressed: isSubmitting ? null : onCancel,
        child: const Text('Cancel'),
      );
      final submit = ElevatedButton(
        onPressed: isSubmitting ? null : onSubmit,
        child: isSubmitting
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : Text(submitLabel),
      );
      if (constraints.maxWidth < 480) {
        return Row(
          children: [
            Expanded(child: cancel),
            const SizedBox(width: 12),
            Expanded(child: submit),
          ],
        );
      }
      return Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          cancel,
          const SizedBox(width: 12),
          submit,
        ],
      );
    },
  );
}

/// Stitch's form + read-only preview layout, stacked on Android.
class ErpFormColumns extends StatelessWidget {
  const ErpFormColumns({
    super.key,
    required this.children,
    required this.aside,
  });
  final List<Widget> children;
  final Widget aside;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final form = Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      );
      if (constraints.maxWidth < 760) {
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [form, const SizedBox(height: 24), aside],
        );
      }
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(flex: 7, child: form),
          const SizedBox(width: 24),
          Expanded(flex: 4, child: aside),
        ],
      );
    },
  );
}

/// A read-only preview of unsaved contact/account fields, matching Stitch forms.
class ErpFormPreview extends StatelessWidget {
  const ErpFormPreview({
    super.key,
    required this.title,
    required this.fields,
    this.note,
  });
  final String title;
  final Map<String, TextEditingController> fields;
  final String? note;
  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: Listenable.merge(fields.values.toList()),
    builder: (context, _) => Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            const Text(
              'Review the information before saving.',
              style: TextStyle(color: ErpColors.muted, fontSize: 13),
            ),
            const SizedBox(height: 20),
            const Divider(),
            for (final entry in fields.entries)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        entry.key,
                        style: const TextStyle(
                          color: ErpColors.muted,
                          fontSize: 13,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        entry.value.text.trim().isEmpty
                            ? '—'
                            : entry.value.text.trim(),
                        textAlign: TextAlign.right,
                      ),
                    ),
                  ],
                ),
              ),
            if (note != null) ...[
              const SizedBox(height: 16),
              ErpInfoBanner(note!),
            ],
          ],
        ),
      ),
    ),
  );
}
