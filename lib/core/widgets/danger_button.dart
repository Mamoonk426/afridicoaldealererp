import 'package:flutter/material.dart';

import '../theme/theme.dart';

class DangerButton extends StatelessWidget {
  const DangerButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon = Icons.delete_outline,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    child: OutlinedButton.icon(
      onPressed: onPressed,
      icon: icon == null ? const SizedBox.shrink() : Icon(icon, size: 18),
      label: Text(label, overflow: TextOverflow.ellipsis, maxLines: 1),
      style: OutlinedButton.styleFrom(
        foregroundColor: context.erp.semantic.error,
        side: BorderSide(color: context.erp.semantic.error),
        minimumSize: Size(0, context.erp.sizes.mobileTapTarget),
      ),
    ),
  );
}
