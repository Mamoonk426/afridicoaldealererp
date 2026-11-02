import 'dart:async';

import 'package:afridicoaldealererp/app/shell/app_shell.dart';
import 'package:afridicoaldealererp/app/theme/app_theme.dart';
import 'package:afridicoaldealererp/core/sync/providers/fresh_install_recovery_provider.dart';
import 'package:afridicoaldealererp/core/sync/services/fresh_install_recovery_service.dart';
import 'package:afridicoaldealererp/features/sync/ui/fresh_install_recovery_screen.dart';
import 'package:afridicoaldealererp/features/authentication/providers/auth_state_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _SignedInAuth extends AppAuthNotifier {
  @override
  AppAuthState build() => const AppAuthState(status: AuthStatus.authenticated);
}

void main() {
  testWidgets('fresh install blocks the workspace while cloud replay runs', (
    tester,
  ) async {
    final pending = Completer<FreshInstallRecoveryResult>();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appAuthStateProvider.overrideWith(_SignedInAuth.new),
          freshInstallRecoveryProvider.overrideWith((ref) => pending.future),
        ],
        child: MaterialApp(theme: AppTheme.light, home: const AppShell()),
      ),
    );
    expect(find.byType(FreshInstallRecoveryScreen), findsOneWidget);
    expect(find.text('Downloading your cloud records'), findsOneWidget);
    expect(find.text('Coal Deals'), findsNothing);
  });

  testWidgets('failed recovery offers retry and validated backup path', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appAuthStateProvider.overrideWith(_SignedInAuth.new),
          freshInstallRecoveryProvider.overrideWith(
            (ref) async => throw StateError('Temporary cloud failure'),
          ),
        ],
        child: MaterialApp(theme: AppTheme.light, home: const AppShell()),
      ),
    );
    await tester.pump();
    expect(find.text('Recovery needs attention'), findsOneWidget);
    expect(find.byKey(const ValueKey('retry_cloud_recovery')), findsOneWidget);
    expect(find.byKey(const ValueKey('open_backup_recovery')), findsOneWidget);
    expect(find.text('Coal Deals'), findsNothing);
  });
}
