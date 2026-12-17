import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/money.dart';
import '../../core/routes.dart';
import '../../core/shift_formatters.dart';
import '../../data/models/active_session.dart';
import '../../data/models/shift.dart';
import '../../state/session_provider.dart';
import '../../state/settings_provider.dart';
import '../../state/shift_provider.dart';
import '../widgets/confirm_dialog.dart';

/// Shows and controls the open shift in [SessionProvider]: worked time, live
/// earnings, client, project and note.
///
/// The one-second ticker only redraws the screen; the time itself comes from
/// the session's timestamps. Leaving the screen keeps the shift running.
class SessionTimerScreen extends StatefulWidget {
  const SessionTimerScreen({super.key});

  @override
  State<SessionTimerScreen> createState() => _SessionTimerScreenState();
}

class _SessionTimerScreenState extends State<SessionTimerScreen> {
  // The server's limits (ShiftRules.cs). It rejects longer text.
  static const _maxTagLength = 50;
  static const _maxNoteLength = 2000;

  final _client = TextEditingController();
  final _project = TextEditingController();
  final _note = TextEditingController();
  late final Timer _ticker;

  /// The last open session, still shown while the screen closes after
  /// Finish or Cancel.
  ActiveSession? _shown;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(
      const Duration(seconds: 1),
      (_) => mounted ? setState(() {}) : null,
    );
  }

  @override
  void dispose() {
    _ticker.cancel();
    _client.dispose();
    _project.dispose();
    _note.dispose();
    super.dispose();
  }

  /// Fills the fields once, when the session is first available.
  void _show(ActiveSession session) {
    if (_shown == null) {
      _client.text = session.client;
      _project.text = session.project;
      _note.text = session.note;
    }
    _shown = session;
  }

  Future<void> _finish() async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Ready to finish?',
      message: 'Save this shift to your history.',
      confirmLabel: 'Finish & save shift',
      cancelLabel: 'Keep tracking',
    );
    if (!confirmed || !mounted) return;
    final store = context.read<ShiftProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final saved = await context.read<SessionProvider>().finish();
    if (!mounted) return;
    if (saved == null) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            store.errorMessage ??
                'Could not save this shift. Please try again.',
          ),
        ),
      );
      return;
    }
    messenger.showSnackBar(
      const SnackBar(content: Text('Shift saved on this device.')),
    );
    Navigator.pushReplacementNamed(
      context,
      AppRoutes.shiftDetail,
      arguments: saved.id,
    );
  }

  Future<void> _cancel() async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Cancel this shift?',
      message:
          'This tracked time will be discarded. '
          'Your other shifts will stay saved.',
      confirmLabel: 'Discard shift',
      cancelLabel: 'Keep tracking',
    );
    if (!confirmed || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    final cancelled = await context.read<SessionProvider>().cancel();
    if (!mounted) return;
    if (!cancelled) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Could not cancel this shift. Please try again.'),
        ),
      );
      return;
    }
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<SessionProvider>();
    final settings = context.watch<SettingsProvider>();
    final theme = Theme.of(context);
    if (provider.session != null) _show(provider.session!);
    final session = _shown;
    if (session == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Current shift')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    final enabled = provider.session != null && !provider.isClosing;
    // Leaves room for the text fields while the keyboard is open.
    final typing = MediaQuery.viewInsetsOf(context).bottom > 0;
    final now = provider.now;
    final worked = session.workedAt(now);
    final paused = now.difference(session.start) - worked;
    final earnings = Shift.earningsFor(
      worked.inMilliseconds,
      settings.hourlyRate,
    );
    final pausedLabel = paused.inMinutes > 0
        ? ' · ${shiftDuration(paused)} paused'
        : '';
    return Scaffold(
      appBar: AppBar(title: const Text('Current shift')),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(24),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: Chip(
                    avatar: Icon(
                      session.isRunning ? Icons.circle : Icons.pause,
                      size: 14,
                    ),
                    label: Text(session.isRunning ? 'Tracking' : 'Paused'),
                  ),
                ),
                const SizedBox(height: 16),
                Text(shiftClock(worked), style: theme.textTheme.displaySmall),
                const SizedBox(height: 8),
                if (settings.hasRate) ...[
                  Text(
                    formatMoney(earnings, settings.currencyCode),
                    style: theme.textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'At your rate of ${formatMoney(settings.hourlyRate, settings.currencyCode)} / hour',
                  ),
                ] else
                  Text(
                    'Set an hourly rate in Settings to see earnings.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                const SizedBox(height: 24),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      'Started ${shiftDateTime(session.start)}$pausedLabel',
                    ),
                  ),
                ),
                if (provider.storeFailed)
                  const _Notice(
                    icon: Icons.warning_amber,
                    title: 'This shift is not saved on the phone',
                    message: 'Keep Spentr open until you finish the shift.',
                  ),
                if (provider.notificationsOff)
                  const _Notice(
                    icon: Icons.notifications_off_outlined,
                    title: 'Notifications are off',
                    message:
                        'The timer still works. To control it from the '
                        'notification, allow notifications for Spentr in your '
                        "phone's settings.",
                  ),
                const SizedBox(height: 16),
                TextField(
                  key: const Key('timer-client'),
                  controller: _client,
                  enabled: enabled,
                  maxLength: _maxTagLength,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'Client (optional)',
                    counterText: '',
                  ),
                  onChanged: (value) => provider.updateDetails(client: value),
                ),
                const SizedBox(height: 16),
                TextField(
                  key: const Key('timer-project'),
                  controller: _project,
                  enabled: enabled,
                  maxLength: _maxTagLength,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'Project (optional)',
                    counterText: '',
                  ),
                  onChanged: (value) => provider.updateDetails(project: value),
                ),
                const SizedBox(height: 16),
                TextField(
                  key: const Key('timer-note'),
                  controller: _note,
                  enabled: enabled,
                  maxLength: _maxNoteLength,
                  minLines: 2,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    labelText: 'Note (optional)',
                    counterText: '',
                  ),
                  onChanged: (value) => provider.updateDetails(note: value),
                ),
              ],
            ),
          ),
          if (!typing)
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FilledButton.icon(
                    onPressed: !enabled
                        ? null
                        : session.isRunning
                        ? provider.pause
                        : provider.resume,
                    icon: Icon(
                      session.isRunning ? Icons.pause : Icons.play_arrow,
                    ),
                    label: Text(
                      session.isRunning ? 'Pause shift' : 'Continue shift',
                    ),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: enabled ? _finish : null,
                    icon: const Icon(Icons.check),
                    label: const Text('Finish shift'),
                  ),
                  const SizedBox(height: 4),
                  TextButton(
                    onPressed: enabled ? _cancel : null,
                    child: const Text('Cancel shift'),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// A problem the user should know about; the timer keeps working.
class _Notice extends StatelessWidget {
  const _Notice({
    required this.icon,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) => Card(
    child: ListTile(
      leading: Icon(icon),
      title: Text(title),
      subtitle: Text(message),
    ),
  );
}
