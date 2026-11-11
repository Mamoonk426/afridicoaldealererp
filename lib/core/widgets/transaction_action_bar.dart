import 'package:flutter/material.dart';

import '../theme/theme.dart';
import 'primary_button.dart';
import 'secondary_button.dart';

class TransactionActionBar extends StatelessWidget {
  const TransactionActionBar({
    super.key,
    required this.onCancel,
    this.onSaveDraft,
    required this.onConfirm,
    this.cancelLabel = 'Cancel',
    this.saveLabel = 'Save Draft',
    this.confirmLabel = 'Confirm',
    this.loading = false,
  });

  final VoidCallback? onCancel;
  final VoidCallback? onSaveDraft;
  final VoidCallback? onConfirm;
  final String cancelLabel;
  final String saveLabel;
  final String confirmLabel;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final actions = [
      SecondaryButton(label: cancelLabel, onPressed: onCancel),
      if (onSaveDraft != null)
        SecondaryButton(label: saveLabel, onPressed: onSaveDraft),
      PrimaryButton(
        label: confirmLabel,
        onPressed: onConfirm,
        loading: loading,
      ),
    ];
    return Material(
      color: context.erp.semantic.surface,
      child: Container(
        width: double.infinity,
        padding: EdgeInsets.fromLTRB(
          context.erp.spacing.md,
          context.erp.spacing.sm,
          context.erp.spacing.md,
          context.erp.spacing.sm + MediaQuery.paddingOf(context).bottom,
        ),
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: context.erp.semantic.border)),
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth < context.erp.sizes.mobileBreakpoint) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var index = 0; index < actions.length; index++) ...[
                    if (index > 0) SizedBox(height: context.erp.spacing.xs),
                    actions[index],
                  ],
                ],
              );
            }
            return Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                for (var index = 0; index < actions.length; index++) ...[
                  if (index > 0) SizedBox(width: context.erp.spacing.xs),
                  actions[index],
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}
