import 'package:flutter/material.dart';

import '../theme/theme.dart';

class SegmentedTabItem<T> {
  const SegmentedTabItem({required this.value, required this.label, this.icon});

  final T value;
  final String label;
  final IconData? icon;
}

class SegmentedTabs<T> extends StatelessWidget {
  const SegmentedTabs({
    super.key,
    required this.items,
    required this.selected,
    required this.onChanged,
  });

  final List<SegmentedTabItem<T>> items;
  final T selected;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final tokens = context.erp;
    return Semantics(
      container: true,
      label: 'View selector',
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Container(
          padding: EdgeInsets.all(tokens.spacing.xxs),
          decoration: BoxDecoration(
            color: tokens.semantic.surfaceSubtle,
            borderRadius: BorderRadius.circular(tokens.radii.control),
            border: Border.all(color: tokens.semantic.border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final item in items)
                _Segment<T>(
                  item: item,
                  selected: item.value == selected,
                  onTap: () => onChanged(item.value),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Segment<T> extends StatelessWidget {
  const _Segment({
    required this.item,
    required this.selected,
    required this.onTap,
  });

  final SegmentedTabItem<T> item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    label: item.label,
    child: Material(
      color: selected ? context.erp.semantic.surface : Colors.transparent,
      borderRadius: BorderRadius.circular(context.erp.radii.control),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(context.erp.radii.control),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: context.erp.sizes.mobileTapTarget,
          ),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: context.erp.spacing.sm),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (item.icon != null) ...[
                  Icon(item.icon, size: 18),
                  SizedBox(width: context.erp.spacing.xs),
                ],
                Text(
                  item.label,
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: selected
                        ? context.erp.semantic.text
                        : context.erp.semantic.textMuted,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
