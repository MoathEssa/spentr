import 'package:spentr/app.dart';
import 'package:spentr/data/local/session_store.dart';
import 'package:spentr/data/local/settings_store.dart';
import 'package:spentr/data/local/sync_cursor_store.dart';
import 'package:spentr/data/remote/spentr_api.dart';
import 'package:spentr/data/remote/token_store.dart';
import 'package:spentr/data/repositories/shift_repository.dart';
import 'package:spentr/data/services/notification_service.dart';
import 'package:spentr/state/auth_provider.dart';

import 'fake_shift_repository.dart';
import 'fake_spentr_api.dart';
import 'memory_session.dart';
import 'memory_settings_store.dart';

class MemoryTokenStore implements TokenStore {
  AuthSession? session;

  @override
  Future<AuthSession?> read() async => session;

  @override
  Future<void> write(AuthSession value) async => session = value;

  @override
  Future<void> clear() async => session = null;
}

class MemoryCursorStore implements SyncCursorStore {
  final Map<String, int> cursors = {};

  @override
  Future<int> read(String userId) async => cursors[userId] ?? 0;

  @override
  Future<void> write(String userId, int cursor) async =>
      cursors[userId] = cursor;
}

/// The whole app with in-memory storage and a fake server, so widget tests
/// need no database, plugin or network.
SpentrApp testApp({
  ShiftRepository? shiftRepository,
  SettingsStore? settingsStore,
  SpentrApi? api,
  TokenStore? tokenStore,
  AuthProvider? authProvider,
  SessionStore? sessionStore,
  NotificationService? notifications,
}) =>
    SpentrApp(
      shiftRepository: shiftRepository ?? FakeShiftRepository(),
      settingsStore: settingsStore ?? MemorySettingsStore(),
      api: api ?? FakeSpentrApi(),
      tokenStore: tokenStore ?? MemoryTokenStore(),
      authProvider: authProvider,
      cursorStore: MemoryCursorStore(),
      connectivity: const Stream.empty(),
      sessionStore: sessionStore ?? MemorySessionStore(),
      notifications: notifications ?? FakeNotificationService(),
    );
