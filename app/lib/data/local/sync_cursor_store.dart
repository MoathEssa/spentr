import 'package:shared_preferences/shared_preferences.dart';

/// Remembers, per account, the server cursor of the last pulled change.
abstract class SyncCursorStore {
  Future<int> read(String userId);
  Future<void> write(String userId, int cursor);
}

class SharedPreferencesCursorStore implements SyncCursorStore {
  static String _key(String userId) => 'sync.cursor.$userId';

  @override
  Future<int> read(String userId) async =>
      (await SharedPreferences.getInstance()).getInt(_key(userId)) ?? 0;

  @override
  Future<void> write(String userId, int cursor) async =>
      (await SharedPreferences.getInstance()).setInt(_key(userId), cursor);
}
