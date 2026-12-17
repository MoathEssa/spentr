import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/money.dart';
import '../../core/routes.dart';
import '../../data/models/sync_status.dart';
import '../../state/auth_provider.dart';
import '../../state/settings_provider.dart';
import '../../state/sync_provider.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/sync_status_text.dart';

/// Settings tab: account and sync, saved rate, and the optional screens.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  Future<void> _signOut(BuildContext context) async {
    final sync = context.read<SyncProvider>();
    final pending = await sync.countPending();
    if (!context.mounted) return;
    final confirmed = await showConfirmDialog(
      context,
      title: 'Sign out?',
      message: pending == 0
          ? 'Your shifts are saved in your account. Sign in again to see them.'
          : '$pending ${pending == 1 ? 'change has' : 'changes have'} not '
                'reached the server yet. They stay on this phone and sync the '
                'next time you sign in with this account.',
      confirmLabel: 'Sign out',
      cancelLabel: 'Cancel',
    );
    if (!confirmed || !context.mounted) return;
    // The app returns to Sign in when the session ends.
    await sync.endSession();
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();
    final auth = context.watch<AuthProvider>();
    final sync = context.watch<SyncProvider>();
    final theme = Theme.of(context);
    final rateLabel = settings.hasRate
        ? '${formatMoney(settings.hourlyRate, settings.currencyCode)} / hour'
        : 'Not set';
    final email = auth.user?.email ?? '';
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Text(
              'Make Spentr work for you.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          if (settings.errorMessage != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Text(
                settings.errorMessage!,
                style: TextStyle(color: theme.colorScheme.error),
              ),
            ),
          const _SectionLabel('Account'),
          ListTile(
            leading: CircleAvatar(
              child: Text(email.isEmpty ? '?' : email[0].toUpperCase()),
            ),
            title: Text(auth.user?.name ?? 'Signed out'),
            subtitle: Text(email),
          ),
          ListTile(
            key: const Key('sync-row'),
            leading: Icon(syncIcon(sync.status)),
            title: const Text('Cloud sync'),
            subtitle: SyncStatusText(sync: sync),
            trailing: sync.status == SyncStatus.syncing
                ? const SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : TextButton(
                    onPressed: sync.syncNow,
                    child: const Text('Sync now'),
                  ),
          ),
          const _SectionLabel('Earnings'),
          ListTile(
            leading: const Icon(Icons.payments_outlined),
            title: const Text('Hourly rate & currency'),
            subtitle: Text(rateLabel),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.pushNamed(context, AppRoutes.rateSettings),
          ),
          const _SectionLabel('Optional features'),
          ListTile(
            leading: const Icon(Icons.ios_share),
            title: const Text('Export & import (O2)'),
            subtitle: const Text('Not completed · optional O2'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.pushNamed(context, AppRoutes.export),
          ),
          ListTile(
            leading: const Icon(Icons.fingerprint),
            title: const Text('App lock (O2)'),
            subtitle: const Text('Not completed · optional O2'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.pushNamed(context, AppRoutes.lock),
          ),
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: () => _signOut(context),
            icon: const Icon(Icons.logout),
            label: const Text('Sign out'),
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.label);
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      child: Text(
        label.toUpperCase(),
        style: theme.textTheme.labelMedium?.copyWith(
          color: theme.colorScheme.primary,
          letterSpacing: 0.8,
        ),
      ),
    );
  }
}
