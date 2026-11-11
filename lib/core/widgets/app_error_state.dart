import 'package:flutter/material.dart';

import '../theme/theme.dart';
import 'app_card.dart';
import 'secondary_button.dart';

class AppErrorState extends StatelessWidget {
  const AppErrorState({
    super.key,
    this.title = 'Something went wrong',
    required this.message,
    this.onRetry,
  });

  final String title;
  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => AppCard(
    semanticLabel: 'Error. $title. $message',
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.error_outline, color: context.erp.semantic.error, size: 32),
        SizedBox(height: context.erp.spacing.sm),
        Text(title, style: Theme.of(context).textTheme.titleMedium),
        SizedBox(height: context.erp.spacing.xxs),
        Text(
          message,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodySmall,
        ),
        if (onRetry != null) ...[
          SizedBox(height: context.erp.spacing.md),
          SecondaryButton(
            label: 'Try again',
            icon: Icons.refresh,
            onPressed: onRetry,
          ),
        ],
      ],
    ),
  );
}
