import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/shell/erp_workflow_screen.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/sync/providers/fresh_install_recovery_provider.dart';
import '../../authentication/providers/auth_state_provider.dart';
import '../../authentication/ui/login_screen.dart';
import '../../backup_restore/ui/backup_restore_screen.dart';
import '../../backup_restore/providers/restore_providers.dart';

/// Startup gate for an empty installation with an existing cloud dealer.
class FreshInstallRecoveryScreen extends ConsumerWidget {
  const FreshInstallRecoveryScreen({super.key, this.error});

  final Object? error;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final applied = ref.watch(recoveryProgressProvider);
    return ErpContentScaffold(
      backgroundColor: ErpColors.canvas,
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 540),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      error == null
                          ? 'Downloading your cloud records'
                          : 'Recovery needs attention',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 12),
                    if (error == null) ...[
                      const LinearProgressIndicator(),
                      const SizedBox(height: 16),
                      Text(
                        '$applied cloud events restored. Checking records and journals before opening the workspace.',
                      ),
                    ] else ...[
                      Text(error.toString()),
                      const SizedBox(height: 12),
                      const Text(
                        'Data already saved in Supabase remains available for another attempt. Changes that never synced or were never backed up cannot be downloaded.',
                      ),
                      const SizedBox(height: 20),
                      Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        children: [
                          OutlinedButton(
                            key: const ValueKey('sign_in_for_recovery'),
                            onPressed: () => Navigator.of(context)
                                .pushReplacement(
                                  MaterialPageRoute<void>(
                                    builder: (_) => const LoginScreen(),
                                  ),
                                ),
                            child: const Text('Sign in online'),
                          ),
                          ElevatedButton(
                            key: const ValueKey('retry_cloud_recovery'),
                            onPressed: () {
                              ref
                                      .read(recoveryProgressProvider.notifier)
                                      .state =
                                  0;
                              ref.invalidate(freshInstallRecoveryProvider);
                            },
                            child: const Text('Retry cloud recovery'),
                          ),
                          OutlinedButton(
                            key: const ValueKey('open_backup_recovery'),
                            onPressed: () async {
                              await Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => const BackupRestoreScreen(
                                    recoveryOnly: true,
                                  ),
                                ),
                              );
                              if (context.mounted) {
                                final restored =
                                    ref
                                        .read(restoreExecutionStateProvider)
                                        .valueOrNull
                                        ?.isSuccess ==
                                    true;
                                final dealerId = ref
                                    .read(appAuthStateProvider)
                                    .user
                                    ?.id;
                                if (restored && dealerId != null) {
                                  await ref
                                      .read(freshInstallRecoveryServiceProvider)
                                      .requireReconciliation(dealerId);
                                }
                                ref.invalidate(freshInstallRecoveryProvider);
                              }
                            },
                            child: const Text('Open Backup & Recovery'),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
