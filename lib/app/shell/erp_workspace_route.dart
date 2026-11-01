import 'package:flutter/material.dart';

import 'widgets/desktop_sidebar.dart';
import 'widgets/app_header.dart';
import '../../features/trucks_drivers/ui/trucks_drivers_screen.dart';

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
      return Scaffold(
        drawer: widget.surface && compact
            ? Drawer(
                child: DesktopSidebar(
                  onDestinationSelected: (_) {
                    Navigator.of(context).popUntil((route) => route.isFirst);
                  },
                  onTruckDriverDirectorySelected: () {
                    Navigator.of(context).pop();
                    TrucksDriversScreen.open(context);
                  },
                ),
              )
            : null,
        body: Row(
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
                    builder: (context) => AppHeader(
                      isCompact: compact,
                      onMenuPressed: widget.surface && compact
                          ? () => Scaffold.of(context).openDrawer()
                          : null,
                    ),
                  ),
                  Expanded(child: widget.child),
                ],
              ),
            ),
          ],
        ),
      );
    },
  );
}
