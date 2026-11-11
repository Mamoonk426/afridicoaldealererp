import 'package:flutter/material.dart';

import 'status_chip.dart';

enum SyncBadgeState { synced, pending, offline, error }

class SyncBadge extends StatelessWidget {
  const SyncBadge({super.key, required this.state, this.pendingCount = 0});

  final SyncBadgeState state;
  final int pendingCount;

  @override
  Widget build(BuildContext context) {
    final (label, tone, icon) = switch (state) {
      SyncBadgeState.synced => (
        'Synced',
        StatusTone.success,
        Icons.cloud_done_outlined,
      ),
      SyncBadgeState.pending => (
        'Pending $pendingCount',
        StatusTone.warning,
        Icons.cloud_upload_outlined,
      ),
      SyncBadgeState.offline => (
        'Offline',
        StatusTone.neutral,
        Icons.cloud_off_outlined,
      ),
      SyncBadgeState.error => (
        'Error',
        StatusTone.error,
        Icons.cloud_sync_outlined,
      ),
    };
    return StatusChip(label: label, tone: tone, icon: icon);
  }
}
