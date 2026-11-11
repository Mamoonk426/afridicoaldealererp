import 'package:flutter/material.dart';

import '../theme/theme.dart';

enum StatusTone { neutral, info, success, warning, error }

class StatusChip extends StatelessWidget {
  const StatusChip({
    super.key,
    required this.label,
    this.tone = StatusTone.neutral,
    this.icon,
  }) : color = null,
       backgroundColor = null;

  const StatusChip.custom({
    super.key,
    required this.label,
    required this.color,
    this.backgroundColor,
    this.icon,
  }) : tone = StatusTone.neutral;

  final String label;
  final StatusTone tone;
  final IconData? icon;
  final Color? color;
  final Color? backgroundColor;

  @override
  Widget build(BuildContext context) {
    final tokens = context.erp;
    final (foreground, surface) = color != null
        ? (color!, backgroundColor ?? color!.withValues(alpha: .10))
        : switch (tone) {
            StatusTone.info => (
              tokens.semantic.info,
              tokens.semantic.infoSurface,
            ),
            StatusTone.success => (
              tokens.semantic.success,
              tokens.semantic.successSurface,
            ),
            StatusTone.warning => (
              tokens.semantic.warning,
              tokens.semantic.warningSurface,
            ),
            StatusTone.error => (
              tokens.semantic.error,
              tokens.semantic.errorSurface,
            ),
            StatusTone.neutral => (
              tokens.semantic.textMuted,
              tokens.semantic.surfaceSubtle,
            ),
          };
    return Semantics(
      label: 'Status: $label',
      child: Container(
        constraints: BoxConstraints(minHeight: tokens.sizes.compactIconChip),
        padding: EdgeInsets.symmetric(
          horizontal: tokens.spacing.xs,
          vertical: tokens.spacing.xxs,
        ),
        decoration: BoxDecoration(
          color: surface,
          borderRadius: BorderRadius.circular(tokens.radii.pill),
          border: Border.all(color: foreground.withValues(alpha: .28)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 14, color: foreground),
              SizedBox(width: tokens.spacing.xxs),
            ],
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelSmall
                    ?.copyWith(color: foreground, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
