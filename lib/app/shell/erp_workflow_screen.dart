import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'erp_workspace_route.dart';

/// A navigable workspace page for entry, review and statement workflows.
class ErpWorkflowScreen extends StatelessWidget {
  const ErpWorkflowScreen({
    super.key,
    required this.title,
    required this.child,
    this.bottomNavigationBar,
    this.showTitle = true,
  });

  final String title;
  final Widget child;
  final Widget? bottomNavigationBar;
  final bool showTitle;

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
  Widget build(BuildContext context) => ErpContentScaffold(
    heading: showTitle ? Text(title) : null,
    alwaysShowBack: true,
    maxWidth: 1400,
    bottomNavigationBar: bottomNavigationBar,
    body: child,
  );
}

/// Content-first detail layout. Navigation and real actions remain accessible
/// without a separate Material AppBar or a duplicate page title.
class ErpContentScaffold extends StatelessWidget {
  const ErpContentScaffold({
    super.key,
    required this.body,
    this.heading,
    this.actions = const [],
    this.tabs,
    this.bottomNavigationBar,
    this.backgroundColor = ErpColors.canvas,
    this.maxWidth = double.infinity,
    this.alwaysShowBack = false,
  });

  final Widget body;
  final Widget? heading;
  final List<Widget> actions;
  final Widget? tabs;
  final Widget? bottomNavigationBar;
  final Color backgroundColor;
  final double maxWidth;
  final bool alwaysShowBack;

  @override
  Widget build(BuildContext context) {
    final showBack = alwaysShowBack || Navigator.of(context).canPop();
    return Scaffold(
      backgroundColor: backgroundColor,
      bottomNavigationBar: bottomNavigationBar,
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth),
            child: SizedBox(
              width: double.infinity,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (showBack || heading != null || actions.isNotEmpty)
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final compact = constraints.maxWidth < 600;
                        final wide = constraints.maxWidth >= 1000;
                        final navigation = Row(
                          children: [
                            if (showBack)
                              BackButton(
                                onPressed: () =>
                                    Navigator.of(context).maybePop(),
                              ),
                            if (heading != null)
                              Expanded(
                                child: DefaultTextStyle(
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleLarge!,
                                  child: heading!,
                                ),
                              )
                            else
                              const Spacer(),
                          ],
                        );
                        final controls = Wrap(
                          alignment: WrapAlignment.end,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 4,
                          runSpacing: 4,
                          children: actions,
                        );
                        return Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: compact ? 12 : 24,
                            vertical: 4,
                          ),
                          child: actions.isEmpty
                              ? navigation
                              : wide || heading == null
                              ? Row(
                                  children: [
                                    Expanded(child: navigation),
                                    Flexible(
                                      child: Align(
                                        alignment: Alignment.centerRight,
                                        child: controls,
                                      ),
                                    ),
                                  ],
                                )
                              : Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [navigation, controls],
                                ),
                        );
                      },
                    ),
                  ?tabs,
                  Expanded(child: body),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
