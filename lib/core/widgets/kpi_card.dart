import 'package:flutter/material.dart';

import '../theme/theme.dart';
import 'app_card.dart';

class KpiCard extends StatelessWidget {
  const KpiCard({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    this.valueColor,
    this.subtitle,
    this.compact = false,
  });

  final String label;
  final String? value;
  final IconData icon;
  final Color? valueColor;
  final String? subtitle;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final tokens = context.erp;
    final color = valueColor ?? tokens.semantic.text;
    final displayValue = value?.trim().isNotEmpty == true ? value! : '—';
    return AppCard(
      semanticLabel:
          '$label: ${value?.trim().isNotEmpty == true ? value : 'unknown'}'
          '${subtitle == null ? '' : ', $subtitle'}',
      padding: EdgeInsets.all(compact ? tokens.spacing.sm : tokens.spacing.md),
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
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelMedium,
                ),
              ),
              SizedBox(width: tokens.spacing.xs),
              Container(
                width: compact
                    ? tokens.sizes.compactIconChip
                    : tokens.sizes.iconChip,
                height: compact
                    ? tokens.sizes.compactIconChip
                    : tokens.sizes.iconChip,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: .08),
                  borderRadius: BorderRadius.circular(tokens.radii.control),
                  border: Border.all(color: color.withValues(alpha: .16)),
                ),
                alignment: Alignment.center,
                child: Icon(icon, color: color, size: compact ? 16 : 20),
              ),
            ],
          ),
          SizedBox(height: compact ? tokens.spacing.xs : tokens.spacing.sm),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              displayValue,
              maxLines: 1,
              style:
                  (compact
                          ? Theme.of(context).textTheme.titleLarge
                          : Theme.of(context).textTheme.headlineMedium)
                      ?.copyWith(
                        color: color,
                        fontWeight: FontWeight.w700,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
            ),
          ),
          if (subtitle != null && subtitle!.isNotEmpty) ...[
            SizedBox(height: tokens.spacing.xxs),
            Text(
              subtitle!,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ],
      ),
    );
  }
}
