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
      color: ErpColors.canvas,
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 8),
      child: Container(
        decoration: BoxDecoration(
          color: ErpColors.surface,
          borderRadius: BorderRadius.circular(ErpRadii.pill),
          border: Border.all(color: ErpColors.border),
          boxShadow: const [
            BoxShadow(
              color: Color(0x060f172a),
              blurRadius: 6,
              offset: Offset(0, 2),
            ),
          ],
        ),
        padding: const EdgeInsets.all(4),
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
      borderRadius: BorderRadius.circular(ErpRadii.pill),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? ErpColors.navy : Colors.transparent,
          borderRadius: BorderRadius.circular(ErpRadii.pill),
          boxShadow: isSelected
              ? const [
                  BoxShadow(
                    color: Color(0x1a0f172a),
                    blurRadius: 6,
                    offset: Offset(0, 2),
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
            final fontSize = isTight ? 11.5 : 12.5;

            return Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  item.icon,
                  size: isTight ? 13 : 15,
                  color: isSelected ? ErpColors.amber : ErpColors.slate,
                ),
                const SizedBox(width: 5),
                Flexible(
                  child: Text(
                    displayLabel,
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: fontSize,
                      fontWeight: isSelected
                          ? FontWeight.w700
                          : FontWeight.w600,
                      color: isSelected ? Colors.white : ErpColors.slate,
                      letterSpacing: isSelected ? 0.1 : 0,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (item.badgeCount != null && item.badgeCount! > 0) ...[
                  const SizedBox(width: 5),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 1.5,
                    ),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? ErpColors.amber
                          : ErpColors.surfaceLow,
                      borderRadius: BorderRadius.circular(ErpRadii.pill),
                    ),
                    child: Text(
                      '${item.badgeCount}',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: isSelected
                            ? ErpColors.charcoal
                            : ErpColors.muted,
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
