import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/active_session.dart';

/// Keeps each account's open shift on the phone until it is finished or
/// cancelled.
abstract class SessionStore {
  Future<ActiveSession?> read(String userId);
  Future<void> write(String userId, ActiveSession session);
  Future<void> clear(String userId);
}

class SharedPreferencesSessionStore implements SessionStore {
  static String _key(String userId) => 'session.active.$userId';

  @override
  Future<ActiveSession?> read(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    // The notification's Pause / Continue run in another isolate, which has
    // its own cache of these values.
    await prefs.reload();
    final raw = prefs.getString(_key(userId));
    if (raw == null) return null;
    try {
      return ActiveSession.fromJson(jsonDecode(raw) as Map<String, Object?>);
    } catch (_) {
      return null; // A damaged entry just means "no open shift".
    }
  }

  @override
  Future<void> write(String userId, ActiveSession session) async {
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setString(_key(userId), jsonEncode(session.toJson()))) {
      throw StateError('The open shift could not be stored.');
    }
  }

  @override
  Future<void> clear(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.remove(_key(userId))) {
      throw StateError('The open shift could not be removed.');
    }
  }
}
