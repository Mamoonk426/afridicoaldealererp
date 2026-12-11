import 'dart:async';
import 'dart:developer' as developer;

import 'desktop_folder_backup_config_service.dart';
import 'desktop_folder_backup_service.dart';

/// Schedules desktop folder backups while the app is open.
///
/// Invariants:
/// - First check runs [startupDelay] after [start] so startup is never blocked.
/// - Subsequent checks run every [interval] (6 hours).
/// - Never runs while a restore is in progress.
/// - Never runs two checks concurrently (the backup service also has its own
///   in-flight guard).
/// - Respects [DesktopFolderBackupConfig.autoBackupEnabled].
/// - Records a visible "not configured" status when no passphrase is set,
///   instead of failing silently.
class DesktopAutoBackupCoordinator {
  DesktopAutoBackupCoordinator({
    required this.backupService,
    required this.configService,
    required this.isRestoreInProgress,
    this.onStatusChanged,
    this.startupDelay = const Duration(seconds: 30),
    this.interval = const Duration(hours: 6),
  });

  final DesktopFolderBackupService backupService;
  final DesktopFolderBackupConfigService configService;

  /// Returns true while a database restore is executing.
  final bool Function() isRestoreInProgress;

  /// Invoked after a check changes backup status so UI caches can refresh.
  final void Function()? onStatusChanged;

  final Duration startupDelay;
  final Duration interval;

  Timer? _startupTimer;
  Timer? _periodicTimer;
  bool _checkInProgress = false;
  bool _started = false;

  bool get isStarted => _started;
  bool get isCheckInProgress => _checkInProgress;

  /// Starts the startup and periodic timers. Idempotent.
  void start() {
    if (_started) return;
    _started = true;
    _startupTimer = Timer(startupDelay, _onTimer);
    _periodicTimer = Timer.periodic(interval, (_) => _onTimer());
  }

  /// Cancels all timers. Idempotent.
  void stop() {
    _started = false;
    _startupTimer?.cancel();
    _startupTimer = null;
    _periodicTimer?.cancel();
    _periodicTimer = null;
  }

  void _onTimer() {
    unawaited(runScheduledCheck());
  }

  /// Runs one due-check now. Exposed for tests and for timer callbacks.
  ///
  /// Returns `null` when nothing ran (auto backup disabled, not due, a restore
  /// is in progress, or another check is already running).
  Future<DesktopBackupRunResult?> runScheduledCheck() async {
    if (_checkInProgress) return null;
    _checkInProgress = true;
    try {
      // Read the restore guard as late as possible so a restore that started
      // while this tick was queued still blocks the backup.
      if (isRestoreInProgress()) {
        return null;
      }

      final config = await configService.loadConfig();
      if (!config.autoBackupEnabled) {
        return null;
      }
      if (!backupService.shouldRunDailyBackup(config)) {
        return null;
      }

      if (!config.hasPassphrase) {
        await configService.recordNotConfigured();
        onStatusChanged?.call();
        return const DesktopBackupRunResult(
          success: false,
          skipped: true,
          errorMessage: DesktopFolderBackupConfigService.notConfiguredMessage,
        );
      }

      final result = await backupService.runDailyBackupIfDue();
      onStatusChanged?.call();
      return result;
    } catch (e, st) {
      developer.log(
        'Automatic desktop backup check failed: $e',
        name: 'DesktopAutoBackupCoordinator',
        error: e,
        stackTrace: st,
      );
      try {
        await configService.recordFailure('Automatic backup check failed: $e');
      } catch (_) {
        // Status recording is best-effort; never crash the app.
      }
      onStatusChanged?.call();
      return null;
    } finally {
      _checkInProgress = false;
    }
  }
}
