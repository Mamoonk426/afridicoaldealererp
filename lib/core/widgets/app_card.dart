import 'package:flutter/material.dart';

import '../theme/theme.dart';

class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding,
    this.onTap,
    this.semanticLabel,
    this.selected = false,
  });

  final Widget child;
  final EdgeInsetsGeometry? padding;
  final VoidCallback? onTap;
  final String? semanticLabel;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final tokens = context.erp;
    final content = Padding(
      padding: padding ?? EdgeInsets.all(tokens.spacing.md),
      child: child,
    );
    return Semantics(
      label: semanticLabel,
      button: onTap != null,
      selected: selected,
      container: true,
      child: Material(
        color: tokens.semantic.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(tokens.radii.card),
          side: BorderSide(
            color: selected ? tokens.semantic.primary : tokens.semantic.border,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: onTap == null
            ? content
            : ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: tokens.sizes.mobileTapTarget,
                ),
                child: InkWell(onTap: onTap, child: content),
              ),
      ),
    );
  }
}
