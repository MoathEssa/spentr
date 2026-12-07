import 'package:flutter/material.dart';

import '../../data/models/sync_status.dart';
import '../../state/sync_provider.dart';

IconData syncIcon(SyncStatus status) => switch (status) {
      SyncStatus.synced => Icons.cloud_done_outlined,
      SyncStatus.syncing => Icons.cloud_sync_outlined,
      SyncStatus.offline => Icons.cloud_off_outlined,
      SyncStatus.failed => Icons.sync_problem_outlined,
    };

/// "Synced just now", "Offline · 2 changes waiting", "Sync could not finish".
String syncSummary(SyncProvider sync, {DateTime? now}) {
  final waiting = sync.pendingChanges == 0
      ? ''
      : ' · ${sync.pendingChanges} ${sync.pendingChanges == 1 ? 'change' : 'changes'} waiting';
  return switch (sync.status) {
    SyncStatus.syncing => 'Syncing…',
    SyncStatus.offline => 'Offline$waiting',
    SyncStatus.failed => 'Sync could not finish$waiting',
    SyncStatus.synced => sync.lastSyncAt == null
        ? 'Not synced yet'
        : 'Synced ${_ago(sync.lastSyncAt!, now ?? DateTime.now())}',
  };
}

String _ago(DateTime then, DateTime now) {
  final minutes = now.difference(then).inMinutes;
  if (minutes < 1) return 'just now';
  if (minutes < 60) return '$minutes min ago';
  final hours = minutes ~/ 60;
  if (hours < 24) return '$hours h ago';
  final days = hours ~/ 24;
  return '$days ${days == 1 ? 'day' : 'days'} ago';
}

class SyncStatusText extends StatelessWidget {
  const SyncStatusText({super.key, required this.sync});

  final SyncProvider sync;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final problem =
        sync.status == SyncStatus.failed || sync.status == SyncStatus.offline;
    return Text(
      syncSummary(sync),
      key: const Key('sync-summary'),
      style: problem ? TextStyle(color: scheme.error) : null,
    );
  }
}
