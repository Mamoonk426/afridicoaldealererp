import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/sync/providers/sync_providers.dart';
import '../../core/sync/providers/fresh_install_recovery_provider.dart';
import '../../features/authentication/providers/auth_state_provider.dart';
import '../../features/authentication/providers/session_inactivity_provider.dart';
import '../../features/banking/ui/banking_screen.dart';
import '../../features/dashboard/ui/dashboard_screen.dart';
import '../../features/deals/ui/deals_screen.dart';
import '../../features/deals/ui/pending_sales_screen.dart';
import '../../features/dispatches/ui/dispatches_screen.dart';
import '../../features/expenses/ui/expenses_screen.dart';
import '../../features/parties/ui/parties_screen.dart';
import '../../features/reports/ui/reports_screen.dart';
import '../../features/settings/ui/settings_screen.dart';
import '../../features/trucks_drivers/ui/trucks_drivers_screen.dart';
import '../../features/sync/ui/fresh_install_recovery_screen.dart';
import '../theme/app_theme.dart';
import 'navigation_provider.dart';
import 'widgets/app_header.dart';
import 'widgets/desktop_sidebar.dart';

class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key});

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  bool _sidebarCollapsed = false;

  Widget _buildBody(AppNavDestination destination) {
    switch (destination) {
      case AppNavDestination.dashboard:
        return const DashboardScreen();
      case AppNavDestination.coalDeals:
        return const DealsScreen();
      case AppNavDestination.pendingSales:
        return const PendingSalesScreen();
      case AppNavDestination.dispatches:
        return const DispatchesScreen();
      case AppNavDestination.parties:
        return const PartiesScreen();
      case AppNavDestination.bankAndCash:
        return const BankingScreen();
      case AppNavDestination.expenses:
        return const ExpensesScreen();
      case AppNavDestination.reports:
        return const ReportsScreen();
      case AppNavDestination.settings:
        return const SettingsScreen();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (ref.watch(appAuthStateProvider).isAuthenticated) {
      final recovery = ref.watch(freshInstallRecoveryProvider);
      if (recovery.isLoading) {
        return const FreshInstallRecoveryScreen();
      }
      if (recovery.hasError) {
        return FreshInstallRecoveryScreen(error: recovery.error);
      }
    }
    ref.watch(syncAutoStartProvider);
    final active = ref.watch(navigationProvider);
    final inactivityService = ref.watch(sessionInactivityServiceProvider);

    if (!inactivityService.isStarted) {
      inactivityService.start();
    }

    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => inactivityService.recordActivity(),
      onPointerMove: (_) => inactivityService.recordActivity(),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isCompact = constraints.maxWidth < 980;

          if (isCompact) {
            return Scaffold(
              key: _scaffoldKey,
              backgroundColor: ErpColors.canvas,
              appBar: PreferredSize(
                preferredSize: Size.fromHeight(
                  60 + MediaQuery.paddingOf(context).top,
                ),
                child: SafeArea(
                  bottom: false,
                  child: AppHeader(
                    isCompact: true,
                    onMenuPressed: () =>
                        _scaffoldKey.currentState?.openDrawer(),
                  ),
                ),
              ),
              drawer: Drawer(
                backgroundColor: ErpColors.charcoal,
                child: SafeArea(
                  child: DesktopSidebar(
                    onDestinationSelected: (_) => Navigator.of(context).pop(),
                    onTruckDriverDirectorySelected: () {
                      _scaffoldKey.currentState?.closeDrawer();
                      TrucksDriversScreen.open(context);
                    },
                  ),
                ),
              ),
              body: SafeArea(child: _buildBody(active)),
            );
          }

          // Standard desktop layout: 1440x900 and 1366x768
          return Scaffold(
            backgroundColor: ErpColors.canvas,
            body: SafeArea(
              child: Row(
                children: [
                  DesktopSidebar(
                    collapsed: _sidebarCollapsed,
                    onToggleCollapsed: () =>
                        setState(() => _sidebarCollapsed = !_sidebarCollapsed),
                  ),
                  Expanded(
                    child: Column(
                      children: [
                        const AppHeader(isCompact: false),
                        Expanded(child: _buildBody(active)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
