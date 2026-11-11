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
import 'models/mobile_tab.dart';
import 'mobile_navigation_groups.dart';
import 'navigation_provider.dart';
import 'shell_breakpoints.dart';
import 'widgets/app_header.dart';
import 'widgets/desktop_sidebar.dart';
import 'widgets/mobile_bottom_navigation.dart';
import 'widgets/mobile_more_screen.dart';
import 'widgets/mobile_tab_sub_bar.dart';

class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key});

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  bool _sidebarCollapsed = false;
  bool _isMoreMenuOpen = false;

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
      case AppNavDestination.trucksDrivers:
        return const TrucksDriversScreen();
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

  Widget _buildMobileBody(AppNavDestination active) {
    if (_isMoreMenuOpen) {
      return const MobileMoreScreen();
    }

    final group = mobileNavigationGroupFor(active);
    if (group != null) {
      return Column(
        children: [
          MobileTabSubBar(
            items: group.items,
            activeDestination: active,
            onSelected: (dest) =>
                ref.read(navigationProvider.notifier).select(dest),
          ),
          Expanded(child: _buildBody(active)),
        ],
      );
    }

    return _buildBody(active);
  }

  void _onMobileTabSelected(MobileTab tab) {
    switch (tab) {
      case MobileTab.home:
        setState(() => _isMoreMenuOpen = false);
        ref
            .read(navigationProvider.notifier)
            .select(AppNavDestination.dashboard);
        break;
      case MobileTab.deals:
        setState(() => _isMoreMenuOpen = false);
        final current = ref.read(navigationProvider);
        if (current != AppNavDestination.coalDeals &&
            current != AppNavDestination.pendingSales) {
          ref
              .read(navigationProvider.notifier)
              .select(AppNavDestination.coalDeals);
        }
        break;
      case MobileTab.dispatch:
        setState(() => _isMoreMenuOpen = false);
        final current = ref.read(navigationProvider);
        if (current != AppNavDestination.dispatches &&
            current != AppNavDestination.trucksDrivers) {
          ref
              .read(navigationProvider.notifier)
              .select(AppNavDestination.dispatches);
        }
        break;
      case MobileTab.finance:
        setState(() => _isMoreMenuOpen = false);
        final current = ref.read(navigationProvider);
        if (current != AppNavDestination.parties &&
            current != AppNavDestination.bankAndCash &&
            current != AppNavDestination.expenses) {
          ref
              .read(navigationProvider.notifier)
              .select(AppNavDestination.parties);
        }
        break;
      case MobileTab.more:
        setState(() => _isMoreMenuOpen = true);
        break;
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
          final isMobile =
              ShellBreakpoints.isCompact(constraints) ||
              ShellBreakpoints.isMobile(context, constraints);

          if (isMobile) {
            return PopScope(
              canPop:
                  !isMobile ||
                  (!_isMoreMenuOpen && active == AppNavDestination.dashboard),
              onPopInvokedWithResult: (didPop, _) {
                if (didPop) return;
                if (_isMoreMenuOpen) {
                  setState(() => _isMoreMenuOpen = false);
                } else if (active != AppNavDestination.dashboard) {
                  ref
                      .read(navigationProvider.notifier)
                      .select(AppNavDestination.dashboard);
                }
              },
              child: Scaffold(
                backgroundColor: ErpColors.canvas,
                appBar: PreferredSize(
                  preferredSize: Size.fromHeight(
                    context.erp.sizes.shellHeader +
                        MediaQuery.paddingOf(context).top,
                  ),
                  child: SafeArea(
                    bottom: false,
                    child: AppHeader(isCompact: true),
                  ),
                ),
                body: SafeArea(bottom: false, child: _buildMobileBody(active)),
                bottomNavigationBar: MobileBottomNavigation(
                  currentDestination: active,
                  onTabSelected: _onMobileTabSelected,
                  isMoreMenuOpen: _isMoreMenuOpen,
                ),
              ),
            );
          }

          // Standard desktop layout starts at the confirmed 900px boundary.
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
