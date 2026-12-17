import 'package:spentr/data/models/shift.dart';
import 'package:spentr/data/models/user.dart';
import 'package:spentr/data/remote/spentr_api.dart';

class _Stored {
  _Stored(this.shift, this.modified);
  Shift shift;
  int modified;
}

/// An in-memory Spentr server with the same rules as the real API:
/// accounts, newer change wins, per-account data and a change cursor.
class FakeSpentrApi implements SpentrApi {
  FakeSpentrApi({this.autoRegister = true});

  /// When true, signing in with an unknown email creates the account, so
  /// widget tests can sign in with any valid details.
  bool autoRegister;

  /// Simulates no connection: every call fails as offline.
  bool offline = false;

  /// Simulates an expired or revoked token on data calls.
  bool rejectTokens = false;

  /// Simulates a sleeping server: sign-in and register answer this late.
  Duration authDelay = Duration.zero;

  final Map<String, String> _passwords = {};
  final Map<String, String> _ids = {};
  final Map<String, Map<String, _Stored>> _shifts = {};
  final Map<String, RemoteSettings> _settings = {};
  int _clock = 0;
  int calls = 0;

  List<Shift> shiftsOf(String email) =>
      (_shifts[_ids[email]]?.values ?? []).map((s) => s.shift).toList();

  RemoteSettings? settingsOf(String email) => _settings[_ids[email]];

  void _check() {
    calls++;
    if (offline) {
      throw const ApiException(
        ApiErrorKind.offline,
        "Can't reach the Spentr server. Check your connection and try again.",
      );
    }
  }

  String _user(String token) {
    _check();
    final id = token.replaceFirst('token-', '');
    if (rejectTokens || !_ids.containsValue(id)) {
      throw const ApiException(
        ApiErrorKind.unauthorized,
        'Your session has ended. Please sign in again.',
      );
    }
    return id;
  }

  AuthSession _session(String email) => AuthSession(
    token: 'token-${_ids[email]}',
    expiresAt: DateTime.now().add(const Duration(days: 30)),
    user: User(id: _ids[email]!, email: email),
  );

  void _create(String email, String password) {
    _passwords[email] = password;
    _ids[email] = 'user-${_ids.length + 1}';
  }

  @override
  Future<AuthSession> register(String email, String password) async {
    if (authDelay > Duration.zero) await Future<void>.delayed(authDelay);
    _check();
    final key = email.toLowerCase();
    if (_passwords.containsKey(key)) {
      throw const ApiException(
        ApiErrorKind.conflict,
        'An account with this email already exists.',
      );
    }
    _create(key, password);
    return _session(key);
  }

  @override
  Future<AuthSession> login(String email, String password) async {
    if (authDelay > Duration.zero) await Future<void>.delayed(authDelay);
    _check();
    final key = email.toLowerCase();
    if (!_passwords.containsKey(key) && autoRegister) _create(key, password);
    if (_passwords[key] != password) {
      throw const ApiException(
        ApiErrorKind.unauthorized,
        'Email or password is incorrect.',
      );
    }
    return _session(key);
  }

  @override
  Future<RemoteSettings> getSettings(String token) async =>
      _settings[_user(token)] ??
      const RemoteSettings(hourlyRate: 0, currencyCode: 'SAR', updatedAt: 0);

  @override
  Future<RemoteSettings> putSettings(
    String token,
    RemoteSettings settings,
  ) async {
    final id = _user(token);
    final current = _settings[id];
    if (current == null || settings.updatedAt > current.updatedAt) {
      _settings[id] = settings;
    }
    return _settings[id]!;
  }

  @override
  Future<ShiftChanges> getShiftChanges(String token, int since) async {
    final id = _user(token);
    final changed =
        (_shifts[id]?.values ?? <_Stored>[])
            .where((s) => s.modified > since)
            .toList()
          ..sort((a, b) => a.modified.compareTo(b.modified));
    return ShiftChanges(
      changed.map((s) => s.shift).toList(),
      changed.isEmpty ? since : changed.last.modified,
    );
  }

  @override
  Future<Shift> putShift(String token, Shift shift) async {
    final id = _user(token);
    final rows = _shifts.putIfAbsent(id, () => {});
    final stored = rows[shift.serverId];
    if (stored != null && !shift.updatedAt.isAfter(stored.shift.updatedAt)) {
      return stored.shift;
    }
    final copy = Shift(
      serverId: shift.serverId,
      start: shift.start,
      end: shift.end,
      durationMs: shift.durationMs,
      note: shift.note,
      tags: shift.tags,
      links: shift.links,
      updatedAt: shift.updatedAt,
      isSynced: true,
      isDeleted: shift.isDeleted,
    );
    rows[shift.serverId!] = _Stored(copy, ++_clock);
    return copy;
  }
}
