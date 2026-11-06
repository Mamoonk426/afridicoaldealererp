import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'package:afridicoaldealererp/app/shell/app_shell.dart';
import 'package:afridicoaldealererp/app/shell/navigation_provider.dart';
import 'package:afridicoaldealererp/app/shell/widgets/desktop_sidebar.dart';
import 'package:afridicoaldealererp/app/theme/app_theme.dart';
import 'package:afridicoaldealererp/core/accounting/projections_providers.dart';
import 'package:afridicoaldealererp/core/identity/identity_providers.dart';
import 'package:afridicoaldealererp/features/bank_cash/providers/owned_account_providers.dart';
import 'package:afridicoaldealererp/features/deals/providers/deal_providers.dart';
import 'package:afridicoaldealererp/features/deliveries/providers/delivery_providers.dart';
import 'package:afridicoaldealererp/features/expenses/providers/expense_providers.dart';
import 'package:afridicoaldealererp/features/parties/providers/party_providers.dart';
import 'package:afridicoaldealererp/features/reports/providers/bank_cash_report_providers.dart';
import 'package:afridicoaldealererp/features/reports/providers/dispatch_report_providers.dart';
import 'package:afridicoaldealererp/features/reports/providers/party_ledger_report_providers.dart';
import 'package:afridicoaldealererp/features/reports/providers/purchase_report_providers.dart';
import 'package:afridicoaldealererp/features/reports/providers/sales_report_providers.dart';
import 'package:afridicoaldealererp/features/settings/providers/settings_providers.dart';
import 'package:afridicoaldealererp/features/weighbridge/providers/weighbridge_providers.dart';

class FakeDealerProfileNotifier extends DealerProfileNotifier {
  FakeDealerProfileNotifier(this._initial);
  final DealerProfile _initial;
  @override
  Future<DealerProfile> build() async => _initial;
}

class FakeNavigationNotifier extends NavigationNotifier {
  FakeNavigationNotifier(this._initial);
  final AppNavDestination _initial;
  @override
  AppNavDestination build() => _initial;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  final testProfile = DealerProfile(
    id: 'prof-1',
    businessName: 'Afridi Coal Traders Quetta',
    address: 'Customs Dry Port Road, Quetta',
    contactPhone: '0300-1234567',
    createdAt: DateTime.utc(2026, 1, 1),
    updatedAt: DateTime.utc(2026, 1, 1),
  );

  final testDevice = DeviceInstallation(
    id: DeviceId('88888888-8888-4888-8888-888888888888'),
    deviceUuid: '99999999-9999-4999-8999-999999999999',
    devicePrefix: 'AND',
    platform: DevicePlatform.mobile,
    createdAt: DateTime.utc(2026, 1, 1),
  );

  Widget createMobileApp({
    AppNavDestination initialNav = AppNavDestination.dashboard,
    Size size = const Size(360, 800),
  }) {
    return ProviderScope(
      overrides: [
        purchaseReportStreamProvider.overrideWith(
          (ref, filter) => const Stream.empty(),
        ),
        salesReportStreamProvider.overrideWith(
          (ref, filter) => const Stream.empty(),
        ),
        allPartiesSummaryStreamProvider.overrideWith(
          (ref, filter) => const Stream.empty(),
        ),
        dealershipLiquidFundsStreamProvider.overrideWith(
          (ref, filter) => const Stream.empty(),
        ),
        businessProfitAndLossStreamProvider.overrideWith(
          (ref, filter) => const Stream.empty(),
        ),
        dispatchReportStreamProvider.overrideWith(
          (ref, filter) => const Stream.empty(),
        ),
        virtualInventoryProvider.overrideWith((ref) => const Stream.empty()),
        navigationProvider.overrideWith(
          () => FakeNavigationNotifier(initialNav),
        ),
        dealerProfileProvider.overrideWith(
          () => FakeDealerProfileNotifier(testProfile),
        ),
        currentDeviceProvider.overrideWith((ref) => Future.value(testDevice)),
        dealsStreamProvider.overrideWith((ref) => Stream.value([])),
        pendingSalesStreamProvider.overrideWith((ref) => Stream.value([])),
        partiesStreamProvider.overrideWith((ref) => Stream.value([])),
        ownedAccountsStreamProvider.overrideWith((ref) => Stream.value([])),
        generalExpensesStreamProvider.overrideWith((ref) => Stream.value([])),
        allWeighmentsProvider.overrideWith((ref) => Stream.value([])),
        allDeliveriesStreamProvider.overrideWith((ref) => Stream.value([])),
      ],
      child: MaterialApp(theme: AppTheme.light, home: const AppShell()),
    );
  }

  group('Mobile 360x800 Responsiveness Across All Screens', () {
    for (final dest in AppNavDestination.values) {
      testWidgets('renders ${dest.label} cleanly without overflow on 360x800', (
        tester,
      ) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(createMobileApp(initialNav: dest));
        await tester.pumpAndSettle();

        expect(
          tester.takeException(),
          isNull,
          reason: 'Screen ${dest.label} threw an exception or overflow',
        );

        // Mobile navigation is fully handled by the bottom bar.
        expect(find.byIcon(LucideIcons.menu), findsNothing);
        expect(find.byType(Drawer), findsNothing);

        // Confirm desktop sidebar is not rendered directly in body
        expect(find.byType(DesktopSidebar), findsNothing);
      });
    }
  });
}
