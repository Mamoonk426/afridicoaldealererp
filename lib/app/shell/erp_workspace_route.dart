import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'widgets/app_header.dart';
import 'widgets/desktop_sidebar.dart';

/// Detail pages hide navigation entirely; surface pages retain sidebar controls.
class ErpWorkspaceRoute extends StatefulWidget {
  const ErpWorkspaceRoute({
    super.key,
    required this.child,
    this.surface = false,
    this.showBackButton = false,
  });
  final Widget child;
  final bool surface;

  /// Opt in for content-only pages that have no Scaffold/AppBar of their own.
  /// Workflow screens already supply Back navigation.
  final bool showBackButton;

  @override
  State<ErpWorkspaceRoute> createState() => _ErpWorkspaceRouteState();
}

class _ErpWorkspaceRouteState extends State<ErpWorkspaceRoute> {
  bool _collapsed = false;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final compact = constraints.maxWidth < 980;
      final mobile =
          constraints.maxWidth < 600 ||
          MediaQuery.sizeOf(context).shortestSide < 600;
      return Scaffold(
        drawer: widget.surface && compact && !mobile
            ? Drawer(
                backgroundColor: ErpColors.charcoal,
                child: SafeArea(
                  child: DesktopSidebar(
                    onDestinationSelected: (_) {
                      Navigator.of(context).popUntil((route) => route.isFirst);
                    },
                  ),
                ),
              )
            : null,
        body: SafeArea(
          child: Row(
            children: [
              if (widget.surface && !compact)
                DesktopSidebar(
                  collapsed: _collapsed,
                  onToggleCollapsed: () =>
                      setState(() => _collapsed = !_collapsed),
                  onDestinationSelected: (_) {
                    Navigator.of(context).popUntil((route) => route.isFirst);
                  },
                ),
              Expanded(
                child: Column(
                  children: [
                    if (widget.surface && compact && !mobile)
                      Builder(
                        builder: (context) => AppHeader(
                          isCompact: true,
                          onMenuPressed: () =>
                              Scaffold.of(context).openDrawer(),
                        ),
                      )
                    else if (widget.showBackButton &&
                        !widget.surface &&
                        Navigator.of(context).canPop())
                      AppHeader(
                        isCompact: compact,
                        onBackPressed: () => Navigator.of(context).maybePop(),
                      ),
                    Expanded(child: widget.child),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}
