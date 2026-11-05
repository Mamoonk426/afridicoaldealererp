import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../navigation_provider.dart';

/// Item descriptor for sub-navigation within mobile navigation groups.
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

/// A compact, sleek segmented pill bar for mobile multi-destination groups (Deals, Dispatch, Finance).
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
    return Container(
      width: double.infinity,
      color: ErpColors.surface,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Container(
        decoration: BoxDecoration(
          color: ErpColors.surfaceLow,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: ErpColors.border),
        ),
        padding: const EdgeInsets.all(3),
        child: Row(
          children: [
            for (final item in items)
              Expanded(
                child: _PillButton(
                  item: item,
                  isSelected: activeDestination == item.destination,
                  onTap: () => onSelected(item.destination),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _PillButton extends StatelessWidget {
  const _PillButton({
    required this.item,
    required this.isSelected,
    required this.onTap,
  });

  final MobileSubTabItem item;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(vertical: 7),
        decoration: BoxDecoration(
          color: isSelected ? ErpColors.surface : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          boxShadow: isSelected
              ? const [
                  BoxShadow(
                    color: Color(0x0c0f172a),
                    blurRadius: 4,
                    offset: Offset(0, 1),
                  ),
                ]
              : null,
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final useShort =
                constraints.maxWidth < 95 && item.shortLabel != null;
            final displayLabel = useShort ? item.shortLabel! : item.label;
            final isTight = constraints.maxWidth < 115;
            final fontSize = isTight ? 11.0 : 12.0;

            return Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  item.icon,
                  size: isTight ? 13 : 15,
                  color: isSelected ? ErpColors.charcoal : ErpColors.muted,
                ),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    displayLabel,
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: fontSize,
                      fontWeight: isSelected
                          ? FontWeight.w700
                          : FontWeight.w600,
                      color: isSelected ? ErpColors.charcoal : ErpColors.muted,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (item.badgeCount != null && item.badgeCount! > 0) ...[
                  const SizedBox(width: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? ErpColors.amber
                          : ErpColors.amber.withValues(alpha: 0.3),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '${item.badgeCount}',
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: ErpColors.charcoal,
                      ),
                    ),
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}
