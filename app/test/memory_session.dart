import 'dart:ui';

import 'package:spentr/data/local/session_store.dart';
import 'package:spentr/data/models/active_session.dart';
import 'package:spentr/data/services/notification_service.dart';

/// The phone's stored sessions. Kept as JSON, like the real store, so a test
/// that "restarts" the app also covers writing and reading the session.
class MemorySessionStore implements SessionStore {
  final Map<String, Map<String, Object?>> saved = {};
  bool failWrites = false;
  bool failClears = false;

  @override
  Future<ActiveSession?> read(String userId) async {
    final json = saved[userId];
    return json == null ? null : ActiveSession.fromJson(json);
  }

  @override
  Future<void> write(String userId, ActiveSession session) async {
    if (failWrites) throw Exception('Simulated write failure');
    saved[userId] = session.toJson();
  }

  @override
  Future<void> clear(String userId) async {
    if (failClears) throw Exception('Simulated clear failure');
    saved.remove(userId);
  }
}

/// Records what the notification shows instead of calling Android.
class FakeNotificationService implements NotificationService {
  FakeNotificationService({this.allowed = true});

  bool allowed;
  int permissionRequests = 0;

  /// The session in the visible notification; null when there is none.
  ActiveSession? shown;
  VoidCallback? openTimer;

  @override
  Future<void> start({
    required VoidCallback onOpenTimer,
    required VoidCallback onSessionChanged,
  }) async =>
      openTimer = onOpenTimer;

  @override
  Future<void> requestPermissionOnce() async => permissionRequests++;

  @override
  Future<bool> areEnabled() async => allowed;

  @override
  Future<void> show(String userId, ActiveSession session, DateTime now) async =>
      shown = session;

  @override
  Future<void> cancel() async => shown = null;
}
