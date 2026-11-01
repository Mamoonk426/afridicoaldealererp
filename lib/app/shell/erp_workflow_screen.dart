import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'erp_workspace_route.dart';

/// A navigable workspace page for entry, review and statement workflows.
class ErpWorkflowScreen extends StatelessWidget {
  const ErpWorkflowScreen({
    super.key,
    required this.title,
    required this.child,
  });

  final String title;
  final Widget child;

  static Future<T?> open<T>(
    BuildContext context, {
    required WidgetBuilder builder,
    String? routeName,
    bool workspace = true,
  }) => Navigator.of(context).push<T>(
    MaterialPageRoute<T>(
      settings: RouteSettings(name: routeName),
      builder: (context) {
        final screen = builder(context);
        return workspace ? ErpWorkspaceRoute(child: screen) : screen;
      },
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: ErpColors.canvas,
    appBar: AppBar(
      leading: BackButton(onPressed: () => Navigator.of(context).maybePop()),
      title: Text(title),
    ),
    body: SafeArea(
      top: false,
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1400),
          child: SizedBox(width: double.infinity, child: child),
        ),
      ),
    ),
  );
}
