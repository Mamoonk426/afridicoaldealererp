import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/theme/app_theme.dart';

/// A compact, scrollable review surface for irreversible deal actions.
class ErpReviewDialog extends StatelessWidget {
  const ErpReviewDialog({
    super.key,
    required this.title,
    required this.subtitle,
    required this.sections,
    required this.confirmLabel,
    required this.onCancel,
    required this.onConfirm,
    this.icon = LucideIcons.clipboardCheck,
    this.accent = ErpColors.amber,
    this.confirmIcon,
    this.footer,
  });

  final String title;
  final String subtitle;
  final List<Widget> sections;
  final String confirmLabel;
  final VoidCallback onCancel;
  final VoidCallback onConfirm;
  final IconData icon;
  final Color accent;
  final IconData? confirmIcon;
  final Widget? footer;

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: accent.withValues(alpha: .13),
            borderRadius: BorderRadius.circular(ErpRadii.control),
          ),
          child: Icon(icon, color: accent, size: 21),
        ),
        const SizedBox(width: 12),
        Expanded(child: Text(title)),
      ],
    ),
    content: SizedBox(
      width: 540,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * .62,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(subtitle, style: Theme.of(context).textTheme.bodyMedium),
              const SizedBox(height: 16),
              for (final section in sections) ...[
                section,
                const SizedBox(height: 12),
              ],
              ?footer,
            ],
          ),
        ),
      ),
    ),
    actions: [
      TextButton(onPressed: onCancel, child: const Text('Cancel')),
      ElevatedButton.icon(
        style: ElevatedButton.styleFrom(
          backgroundColor: ErpColors.navy,
          foregroundColor: Colors.white,
        ),
        onPressed: onConfirm,
        icon: Icon(confirmIcon ?? LucideIcons.check, size: 16),
        label: Text(confirmLabel),
      ),
    ],
  );
}

class ErpReviewSection extends StatelessWidget {
  const ErpReviewSection({
    super.key,
    required this.title,
    required this.icon,
    required this.children,
    this.color = ErpColors.amberDark,
  });

  final String title;
  final IconData icon;
  final Color color;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: color.withValues(alpha: .055),
      borderRadius: BorderRadius.circular(ErpRadii.control),
      border: Border.all(color: color.withValues(alpha: .22)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, color: color, size: 17),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  color: color,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        ...children,
      ],
    ),
  );
}

class ErpReviewRow extends StatelessWidget {
  const ErpReviewRow({
    super.key,
    required this.label,
    required this.value,
    this.valueColor,
    this.emphasized = false,
  });

  final String label;
  final String value;
  final Color? valueColor;
  final bool emphasized;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(fontSize: 13, color: ErpColors.muted),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: TextStyle(
              fontSize: emphasized ? 14 : 13,
              fontWeight: emphasized ? FontWeight.w700 : FontWeight.w600,
              color: valueColor ?? ErpColors.charcoal,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    ),
  );
}

class ErpReviewBullet extends StatelessWidget {
  const ErpReviewBullet(this.text, {super.key, this.color = ErpColors.success});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(LucideIcons.check, color: color, size: 14),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(text, style: Theme.of(context).textTheme.bodySmall),
        ),
      ],
    ),
  );
}

class ErpReviewNotice extends StatelessWidget {
  const ErpReviewNotice(
    this.text, {
    super.key,
    this.color = ErpColors.amberDark,
  });

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: color.withValues(alpha: .08),
      borderRadius: BorderRadius.circular(ErpRadii.control),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(LucideIcons.info, size: 17, color: color),
        const SizedBox(width: 8),
        Expanded(
          child: Text(text, style: Theme.of(context).textTheme.bodySmall),
        ),
      ],
    ),
  );
}
