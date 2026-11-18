import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/theme/app_theme.dart';

/// Semantic types for app-wide centralized notifications and toasts.
enum ErpToastType { success, error, warning, info, neutral }

/// A clean, modern, floating pill-style toast notification system for the ERP app.
///
/// Features:
/// - Floating rounded glass/card aesthetic with subtle shadow and border.
/// - Distinct color themes and matching Lucide icons for each purpose.
/// - Optional title, message, and customizable action button.
/// - Safe dismissal, auto-hide duration, and duplicate suppression.
abstract final class ErpToast {
  /// Shows a success toast (e.g., deal saved, voucher posted, password reset).
  static void success(
    BuildContext context, {
    required String message,
    String? title,
    Duration duration = const Duration(seconds: 3),
    VoidCallback? onAction,
    String? actionLabel,
  }) {
    show(
      context,
      type: ErpToastType.success,
      message: message,
      title: title,
      duration: duration,
      onAction: onAction,
      actionLabel: actionLabel,
    );
  }

  /// Shows an error toast (e.g., failed sync, validation issue, AuthException).
  static void error(
    BuildContext context, {
    required String message,
    String? title,
    Duration duration = const Duration(seconds: 4),
    VoidCallback? onAction,
    String? actionLabel,
  }) {
    show(
      context,
      type: ErpToastType.error,
      message: message,
      title: title,
      duration: duration,
      onAction: onAction,
      actionLabel: actionLabel,
    );
  }

  /// Shows a warning toast (e.g., weighbridge shortage review, unsaved drafts, rate limits).
  static void warning(
    BuildContext context, {
    required String message,
    String? title,
    Duration duration = const Duration(seconds: 4),
    VoidCallback? onAction,
    String? actionLabel,
  }) {
    show(
      context,
      type: ErpToastType.warning,
      message: message,
      title: title,
      duration: duration,
      onAction: onAction,
      actionLabel: actionLabel,
    );
  }

  /// Shows an informational toast (e.g., sync in progress, queued items, network state).
  static void info(
    BuildContext context, {
    required String message,
    String? title,
    Duration duration = const Duration(seconds: 3),
    VoidCallback? onAction,
    String? actionLabel,
  }) {
    show(
      context,
      type: ErpToastType.info,
      message: message,
      title: title,
      duration: duration,
      onAction: onAction,
      actionLabel: actionLabel,
    );
  }

  /// Shows a neutral/dark toast for subtle system feedback or copy-to-clipboard.
  static void neutral(
    BuildContext context, {
    required String message,
    String? title,
    Duration duration = const Duration(seconds: 2),
    VoidCallback? onAction,
    String? actionLabel,
  }) {
    show(
      context,
      type: ErpToastType.neutral,
      message: message,
      title: title,
      duration: duration,
      onAction: onAction,
      actionLabel: actionLabel,
    );
  }

  /// Centralized invocation method rendering a modern, minimal floating SnackBar card.
  static void show(
    BuildContext context, {
    required ErpToastType type,
    required String message,
    String? title,
    Duration duration = const Duration(seconds: 3),
    VoidCallback? onAction,
    String? actionLabel,
  }) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;

    messenger.hideCurrentSnackBar();

    final themeData = _resolveToastTheme(type);

    messenger.showSnackBar(
      SnackBar(
        elevation: 0,
        backgroundColor: Colors.transparent,
        behavior: SnackBarBehavior.floating,
        duration: duration,
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        padding: EdgeInsets.zero,
        content: _ToastCard(
          theme: themeData,
          message: message,
          title: title,
          actionLabel: actionLabel,
          onAction: () {
            messenger.hideCurrentSnackBar();
            onAction?.call();
          },
          onDismiss: () => messenger.hideCurrentSnackBar(),
        ),
      ),
    );
  }

  static _ToastThemeData _resolveToastTheme(ErpToastType type) {
    switch (type) {
      case ErpToastType.success:
        return const _ToastThemeData(
          icon: LucideIcons.circleCheck,
          accentColor: ErpColors.success,
          backgroundColor: Color(0xffffffff),
          borderColor: Color(0xffa7f3d0), // Emerald 200
          iconBackgroundColor: Color(0xffecfdf5), // Emerald 50
          textColor: ErpColors.charcoal,
          subtitleColor: Color(0xff475569),
        );
      case ErpToastType.error:
        return const _ToastThemeData(
          icon: LucideIcons.circleAlert,
          accentColor: ErpColors.error,
          backgroundColor: Color(0xffffffff),
          borderColor: Color(0xfffecaca), // Red 200
          iconBackgroundColor: Color(0xfffef2f2), // Red 50
          textColor: ErpColors.charcoal,
          subtitleColor: Color(0xff475569),
        );
      case ErpToastType.warning:
        return const _ToastThemeData(
          icon: LucideIcons.triangleAlert,
          accentColor: ErpColors.amberDark,
          backgroundColor: Color(0xffffffff),
          borderColor: Color(0xfffde68a), // Amber 200
          iconBackgroundColor: Color(0xfffffbeb), // Amber 50
          textColor: ErpColors.charcoal,
          subtitleColor: Color(0xff475569),
        );
      case ErpToastType.info:
        return const _ToastThemeData(
          icon: LucideIcons.info,
          accentColor: ErpColors.info,
          backgroundColor: Color(0xffffffff),
          borderColor: Color(0xffbfdbfe), // Blue 200
          iconBackgroundColor: Color(0xffeff6ff), // Blue 50
          textColor: ErpColors.charcoal,
          subtitleColor: Color(0xff475569),
        );
      case ErpToastType.neutral:
        return const _ToastThemeData(
          icon: LucideIcons.bell,
          accentColor: ErpColors.amber,
          backgroundColor: ErpColors.navy,
          borderColor: ErpColors.navySoft,
          iconBackgroundColor: Color(0xff1e293b),
          textColor: Colors.white,
          subtitleColor: Color(0xffcbd5e1),
        );
    }
  }
}

class _ToastThemeData {
  const _ToastThemeData({
    required this.icon,
    required this.accentColor,
    required this.backgroundColor,
    required this.borderColor,
    required this.iconBackgroundColor,
    required this.textColor,
    required this.subtitleColor,
  });

  final IconData icon;
  final Color accentColor;
  final Color backgroundColor;
  final Color borderColor;
  final Color iconBackgroundColor;
  final Color textColor;
  final Color subtitleColor;
}

class _ToastCard extends StatelessWidget {
  const _ToastCard({
    required this.theme,
    required this.message,
    this.title,
    this.actionLabel,
    this.onAction,
    this.onDismiss,
  });

  final _ToastThemeData theme;
  final String message;
  final String? title;
  final String? actionLabel;
  final VoidCallback? onAction;
  final VoidCallback? onDismiss;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(maxWidth: 520),
      decoration: BoxDecoration(
        color: theme.backgroundColor,
        borderRadius: BorderRadius.circular(ErpRadii.card),
        border: Border.all(color: theme.borderColor, width: 1.2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            offset: const Offset(0, 8),
            blurRadius: 20,
            spreadRadius: -2,
          ),
          BoxShadow(
            color: theme.accentColor.withValues(alpha: 0.06),
            offset: const Offset(0, 2),
            blurRadius: 6,
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Left Accent Indicator Strip
            Container(width: 5, color: theme.accentColor),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    // Leading Icon with soft circular background
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: theme.iconBackgroundColor,
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: Icon(
                        theme.icon,
                        size: 20,
                        color: theme.accentColor,
                      ),
                    ),
                    const SizedBox(width: 12),
                    // Title and Message
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (title != null && title!.trim().isNotEmpty) ...[
                            Text(
                              title!,
                              style: TextStyle(
                                color: theme.textColor,
                                fontWeight: FontWeight.w700,
                                fontSize: 14,
                                height: 1.2,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                          ],
                          Text(
                            message,
                            style: TextStyle(
                              color: title != null
                                  ? theme.subtitleColor
                                  : theme.textColor,
                              fontSize: 13.5,
                              fontWeight: title != null
                                  ? FontWeight.w400
                                  : FontWeight.w500,
                              height: 1.35,
                            ),
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    // Optional Action Button
                    if (actionLabel != null && onAction != null) ...[
                      const SizedBox(width: 8),
                      TextButton(
                        onPressed: onAction,
                        style: TextButton.styleFrom(
                          foregroundColor: theme.accentColor,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          visualDensity: VisualDensity.compact,
                          textStyle: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                        child: Text(actionLabel!),
                      ),
                    ],
                    // Dismiss close icon
                    if (onDismiss != null) ...[
                      const SizedBox(width: 4),
                      InkWell(
                        onTap: onDismiss,
                        borderRadius: BorderRadius.circular(ErpRadii.pill),
                        child: Padding(
                          padding: const EdgeInsets.all(4),
                          child: Icon(
                            LucideIcons.x,
                            size: 16,
                            color: theme.subtitleColor.withValues(alpha: 0.6),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
