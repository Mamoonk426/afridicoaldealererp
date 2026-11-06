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
  });
  final Widget child;
  final bool surface;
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
                    Builder(
                      builder: (context) {
                        final canPop = Navigator.of(context).canPop();
                        return AppHeader(
                          isCompact: compact,
                          onBackPressed: !widget.surface && canPop
                              ? () => Navigator.of(context).pop()
                              : null,
                          onMenuPressed: widget.surface && compact && !mobile
                              ? () => Scaffold.of(context).openDrawer()
                              : null,
                        );
                      },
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
