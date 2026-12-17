import 'dart:async';
import 'dart:isolate';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/shift_formatters.dart';
import '../local/session_store.dart';
import '../models/active_session.dart';

/// The ongoing notification of the open shift. Tests use an in-memory fake.
abstract class NotificationService {
  /// [onOpenTimer]: the user tapped the notification or *Open timer*, also
  /// when that tap launched the app. [onSessionChanged]: *Pause* or
  /// *Continue* changed the stored session.
  Future<void> start({
    required VoidCallback onOpenTimer,
    required VoidCallback onSessionChanged,
  });

  /// Asks for the Android 13+ permission, but only the first time.
  Future<void> requestPermissionOnce();

  Future<bool> areEnabled();
  Future<void> show(String userId, ActiveSession session, DateTime now);
  Future<void> cancel();
}

/// Android implementation. On other platforms every call does nothing.
class LocalNotificationService implements NotificationService {
  static const _id = 1;
  static const _icon = 'ic_stat_timer';
  static const _pauseAction = 'pause';
  static const _continueAction = 'continue';
  static const _openAction = 'open';
  static const _askedKey = 'notifications.permission_asked';

  /// Name under which the running app can be reached from the background
  /// isolate that handles Pause and Continue.
  static const _portName = 'spentr.session_changed';

  final _plugin = FlutterLocalNotificationsPlugin();
  ReceivePort? _port;

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  @override
  Future<void> start({
    required VoidCallback onOpenTimer,
    required VoidCallback onSessionChanged,
  }) async {
    if (_android == null) return;
    _port?.close();
    final port = _port = ReceivePort()..listen((_) => onSessionChanged());
    IsolateNameServer.removePortNameMapping(_portName);
    IsolateNameServer.registerPortWithName(port.sendPort, _portName);

    await _plugin.initialize(
      const InitializationSettings(
        android: AndroidInitializationSettings(_icon),
      ),
      onDidReceiveNotificationResponse: (_) => onOpenTimer(),
      onDidReceiveBackgroundNotificationResponse: onNotificationAction,
    );
    final launch = await _plugin.getNotificationAppLaunchDetails();
    if (launch?.didNotificationLaunchApp ?? false) onOpenTimer();
  }

  @override
  Future<void> requestPermissionOnce() async {
    final android = _android;
    if (android == null) return;
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(_askedKey) ?? false) return;
    await prefs.setBool(_askedKey, true);
    await android.requestNotificationsPermission();
  }

  @override
  Future<bool> areEnabled() async =>
      await _android?.areNotificationsEnabled() ?? true;

  /// While running, Android itself counts the time up from `when`, so the
  /// notification stays correct without the app being alive.
  @override
  Future<void> show(String userId, ActiveSession session, DateTime now) async {
    final worked = session.workedAt(now);
    final running = session.isRunning;
    await _android?.show(
      _id,
      running ? 'Shift in progress' : 'Shift paused',
      running
          ? 'Started ${shiftDateTime(session.start)}'
          : '${shiftClock(worked)} worked so far',
      payload: userId,
      notificationDetails: AndroidNotificationDetails(
        'active_shift',
        'Shift timer',
        channelDescription: 'Shows the shift you are timing.',
        icon: _icon,
        playSound: false,
        enableVibration: false,
        onlyAlertOnce: true,
        ongoing: true,
        autoCancel: false,
        category: AndroidNotificationCategory.stopwatch,
        showWhen: running,
        usesChronometer: running,
        when: now.subtract(worked).millisecondsSinceEpoch,
        actions: [
          running
              ? const AndroidNotificationAction(
                  _pauseAction,
                  'Pause',
                  cancelNotification: false,
                )
              : const AndroidNotificationAction(
                  _continueAction,
                  'Continue',
                  cancelNotification: false,
                ),
          const AndroidNotificationAction(
            _openAction,
            'Open timer',
            showsUserInterface: true,
            cancelNotification: false,
          ),
        ],
      ),
    );
  }

  @override
  Future<void> cancel() async => _android?.cancel(_id);
}

/// Handles *Pause* and *Continue*. Android runs this in a separate isolate,
/// whether Spentr is open or not, so it cannot reach SessionProvider. It
/// changes the stored session and then tells the app, if it is running, to
/// read it again.
@pragma('vm:entry-point')
Future<void> onNotificationAction(NotificationResponse response) async {
  final userId = response.payload;
  if (userId == null) return;
  DartPluginRegistrant.ensureInitialized();
  await applyNotificationAction(
    actionId: response.actionId,
    userId: userId,
    store: SharedPreferencesSessionStore(),
    notifications: LocalNotificationService(),
    now: DateTime.now(),
  );
  IsolateNameServer.lookupPortByName(LocalNotificationService._portName)
      ?.send(null);
}

/// The part of [onNotificationAction] that does not need Android.
@visibleForTesting
Future<void> applyNotificationAction({
  required String? actionId,
  required String userId,
  required SessionStore store,
  required NotificationService notifications,
  required DateTime now,
}) async {
  final session = await store.read(userId);
  if (session == null) return notifications.cancel(); // Already closed.
  final next = switch (actionId) {
    LocalNotificationService._pauseAction => session.pausedAt(now),
    LocalNotificationService._continueAction => session.continuedAt(now),
    _ => session,
  };
  if (!identical(next, session)) await store.write(userId, next);
  await notifications.show(userId, next, now);
}
