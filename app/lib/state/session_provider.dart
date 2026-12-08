import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/uuid.dart';
import '../data/local/session_store.dart';
import '../data/models/active_session.dart';
import '../data/models/shift.dart';
import '../data/services/notification_service.dart';
import 'shift_provider.dart';

/// Owns the open shift of the signed-in account (E1).
///
/// Every change is written to [SessionStore], so a running or paused shift
/// survives closing the app, killing it and rebooting. Changes run one at a
/// time, in order. *Finish* saves through [ShiftProvider], which also starts
/// the sync.
class SessionProvider extends ChangeNotifier {
  SessionProvider({
    required SessionStore store,
    required ShiftProvider shifts,
    required NotificationService notifications,
    DateTime Function()? now,
  })  : _store = store,
        _shifts = shifts,
        _notifications = notifications,
        _now = now ?? DateTime.now {
    _shifts.addListener(_dropIfAlreadySaved);
  }

  final SessionStore _store;
  final ShiftProvider _shifts;
  final NotificationService _notifications;
  final DateTime Function() _now;

  String? _userId;
  ActiveSession? _session;
  bool _closing = false;
  bool _storeFailed = false;
  bool _notificationsOff = false;
  bool _asking = false;
  bool _disposed = false;
  Future<void> _tail = Future<void>.value();
  Future<void> _notificationTail = Future<void>.value();

  /// The open shift, or null when nothing is being timed.
  ActiveSession? get session => _session;

  /// True while *Finish* or *Cancel* is being carried out.
  bool get isClosing => _closing;

  /// True when the phone could not store the latest change, so the open
  /// shift would be lost or out of date after a restart.
  bool get storeFailed => _storeFailed;

  /// True when Android does not let Spentr show the timer notification.
  /// Not while the user is still answering the permission question.
  bool get notificationsOff => _notificationsOff && !_asking;

  DateTime get now => _now();

  /// Worked time right now, calculated from the stored timestamps.
  Duration get worked => _session?.workedAt(_now()) ?? Duration.zero;

  void _emit() {
    if (!_disposed) notifyListeners();
  }

  Future<T> _enqueue<T>(Future<T> Function() action) {
    final result = _tail.then((_) => action());
    _tail = result.then((_) {}, onError: (_) {});
    return result;
  }

  /// Opens the saved session of the account that is signed in. Null (signed
  /// out) hides the session and its notification but keeps it on the phone
  /// for the next time that account signs in.
  Future<void> useAccount(String? userId) {
    _userId = userId;
    _session = null;
    _storeFailed = false;
    _emit();
    return _enqueue(() => _load(userId));
  }

  /// Reads the session again, after the notification's Pause or Continue
  /// changed it or when the user comes back to the app.
  Future<void> refresh() => _enqueue(() => _load(_userId));

  Future<void> _load(String? userId) async {
    // After a failed write, memory is newer than the phone's copy.
    if (userId != null && !_storeFailed) {
      ActiveSession? saved;
      try {
        saved = await _store.read(userId);
      } catch (_) {
        saved = _session;
      }
      if (userId != _userId) return; // Signed out while reading.
      _session = saved;
      _emit();
      _dropIfAlreadySaved();
    }
    await _updateNotification();
  }

  /// Starts a shift. If one is already open it is kept, so there is never
  /// more than one.
  Future<void> start() => _enqueue(() async {
        if (_userId == null || _session != null) return;
        final now = _now();
        _asking = true;
        await _change(ActiveSession(
          id: newUuid(),
          start: now,
          status: SessionStatus.running,
          segmentStart: now,
        ));
        // Not awaited: the timer must not wait for the permission dialog.
        unawaited(_askForNotifications());
      });

  Future<void> pause() => _enqueue(() async {
        final session = _session;
        if (session == null || !session.isRunning) return;
        await _change(session.pausedAt(_now()));
        unawaited(_updateNotification());
      });

  /// Continues a paused shift.
  Future<void> resume() => _enqueue(() async {
        final session = _session;
        if (session == null || session.isRunning) return;
        await _change(session.continuedAt(_now()));
        unawaited(_updateNotification());
      });

  Future<void> updateDetails({String? note, String? client, String? project}) =>
      _enqueue(() async {
        final session = _session;
        if (session == null) return;
        await _change(
            session.withDetails(note: note, client: client, project: project));
      });

  Future<void> _change(ActiveSession next) async {
    final userId = _userId;
    if (userId == null) return;
    _session = next;
    _emit();
    var failed = false;
    try {
      await _store.write(userId, next);
    } catch (_) {
      failed = true; // The timer keeps working in memory.
    }
    if (userId != _userId || failed == _storeFailed) return;
    _storeFailed = failed;
    _emit();
  }

  /// Saves the open shift through [ShiftProvider] and closes it. Returns
  /// null, and keeps the session open, when the shift could not be saved.
  Future<Shift?> finish() => _close((userId) async {
        final session = _session!;
        final saved = await _shifts.save(_toShift(session, _now()));
        if (saved == null) return null;
        try {
          await _store.clear(userId);
        } catch (_) {
          // The shift is saved. If this session is read again, its id
          // shows that and _dropIfAlreadySaved removes it.
        }
        return saved;
      });

  /// Discards the open shift without saving anything. Returns false when it
  /// could not be removed from the phone.
  Future<bool> cancel() async =>
      await _close((userId) async {
        try {
          await _store.clear(userId);
          return true;
        } catch (_) {
          return null;
        }
      }) ??
      false;

  /// Runs [action] once, however often the button is tapped, and closes the
  /// session if it returns a result. [action] gets the session's account,
  /// because the user can sign out while it runs.
  Future<T?> _close<T>(Future<T?> Function(String userId) action) async {
    if (_closing) return null;
    _closing = true;
    _emit();
    try {
      return await _enqueue(() async {
        final userId = _userId;
        if (userId == null || _session == null) return null;
        final result = await action(userId);
        if (result != null && userId == _userId) {
          _session = null;
          _storeFailed = false;
          unawaited(_updateNotification());
        }
        return result;
      });
    } finally {
      _closing = false;
      _emit();
    }
  }

  static Shift _toShift(ActiveSession session, DateTime now) {
    // Paused time is already excluded from the worked duration.
    final end = now.isAfter(session.start)
        ? now
        : session.start.add(const Duration(seconds: 1));
    final worked = session.workedAt(now).inMilliseconds;
    final window = end.difference(session.start).inMilliseconds;
    return Shift(
      serverId: session.id,
      start: session.start.toUtc(),
      end: end.toUtc(),
      durationMs: worked > window ? window : worked,
      note: session.note.trim(),
      tags: session.tags,
      updatedAt: now.toUtc(),
    );
  }

  /// The app can be killed after *Finish* saved the shift but before the
  /// session was cleared. The shift has the session's id, so the leftover
  /// session is removed instead of being offered (and saved) again.
  void _dropIfAlreadySaved() {
    final id = _session?.id;
    if (_closing || id == null) return;
    if (_shifts.shifts.any((shift) => shift.serverId == id)) cancel();
  }

  /// Connects the notification: *Open timer* calls [onOpenTimer] once the
  /// saved session has been read, and only if a shift is open.
  Future<void> listenToNotifications(
      {required VoidCallback onOpenTimer}) async {
    try {
      await _notifications.start(
        onSessionChanged: refresh,
        onOpenTimer: () async {
          await refresh();
          if (!_disposed && _session != null) onOpenTimer();
        },
      );
    } catch (_) {
      // The timer works without notifications.
    }
  }

  Future<void> _askForNotifications() async {
    try {
      await _notifications.requestPermissionOnce();
    } catch (_) {
      // Shown as "Notifications are off" if it was not granted.
    }
    await _updateNotification();
    _asking = false;
    _emit();
  }

  /// Makes the notification match the session. Updates run in order and
  /// each one reads the latest session, so the last one always wins.
  Future<void> _updateNotification() =>
      _notificationTail = _notificationTail.then((_) async {
        try {
          final off = !await _notifications.areEnabled();
          final userId = _userId;
          final session = _session;
          if (userId == null || session == null) {
            await _notifications.cancel();
          } else if (!off) {
            await _notifications.show(userId, session, _now());
          }
          if (off == _notificationsOff) return;
          _notificationsOff = off;
          _emit();
        } catch (_) {
          // A notification problem must never affect the timer.
        }
      });

  @override
  void dispose() {
    _disposed = true;
    _shifts.removeListener(_dropIfAlreadySaved);
    super.dispose();
  }
}
