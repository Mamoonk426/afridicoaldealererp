import 'package:flutter/material.dart';

import '../../../core/widgets/segmented_tabs.dart';
import '../../theme/app_theme.dart';
import '../navigation_provider.dart';

class MobileSubTabItem {
  const MobileSubTabItem({
    required this.destination,
    required this.label,
    required this.icon,
    this.shortLabel,
    this.badgeCount,
  });

  final AppNavDestination destination;
  final String label;
  final String? shortLabel;
  final IconData icon;
  final int? badgeCount;
}

class MobileTabSubBar extends StatelessWidget {
  const MobileTabSubBar({
    super.key,
    required this.items,
    required this.activeDestination,
    required this.onSelected,
  });

  final List<MobileSubTabItem> items;
  final AppNavDestination activeDestination;
  final ValueChanged<AppNavDestination> onSelected;

  @override
  Widget build(BuildContext context) {
    final tokens = context.erp;
    return Material(
      color: tokens.semantic.surface,
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: tokens.spacing.sm,
          vertical: tokens.spacing.xs,
        ),
        child: SegmentedTabs<AppNavDestination>(
          selected: activeDestination,
          items: [
            for (final item in items)
              SegmentedTabItem(
                value: item.destination,
                label: _displayLabel(item),
                icon: item.icon,
              ),
          ],
          onChanged: onSelected,
        ),
      ),
    );
  }

  String _displayLabel(MobileSubTabItem item) {
    final base = item.label;
    final count = item.badgeCount;
    return count != null && count > 0 ? '$base ($count)' : base;
  }
}
