import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/local/sync_cursor_store.dart';
import '../data/models/sync_status.dart';
import '../data/remote/spentr_api.dart';
import '../data/repositories/shift_repository.dart';
import 'auth_provider.dart';
import 'settings_provider.dart';
import 'shift_provider.dart';

/// Offline-first sync between the phone's SQLite database and the Web API.
///
/// Every change is saved on the phone first. A sync then:
/// 1. pushes the rate/currency and each pending shift (the server keeps the
///    newer change and answers with the version that won),
/// 2. pulls every shift the server stored after the last cursor (changes
///    from the user's other devices), and
/// 3. reloads [ShiftProvider] so every screen shows the result.
///
/// It runs after sign-in, after each local change, when the connection
/// returns, and on pull-to-refresh or *Sync now*.
class SyncProvider extends ChangeNotifier {
  SyncProvider({
    required SpentrApi api,
    required AuthProvider auth,
    required ShiftRepository repository,
    required ShiftProvider shifts,
    required SettingsProvider settings,
    required SyncCursorStore cursors,
    Stream<bool>? connectivity,
    this.debounce = const Duration(milliseconds: 800),
  })  : _api = api,
        _auth = auth,
        _repository = repository,
        _shifts = shifts,
        _settings = settings,
        _cursors = cursors {
    _connectivity = connectivity?.listen(_onConnectivity);
  }

  final SpentrApi _api;
  final AuthProvider _auth;
  final ShiftRepository _repository;
  final ShiftProvider _shifts;
  final SettingsProvider _settings;
  final SyncCursorStore _cursors;
  final Duration debounce;
  StreamSubscription<bool>? _connectivity;

  SyncStatus _status = SyncStatus.synced;
  String? _errorMessage;
  int _pending = 0;
  bool _running = false;
  bool _again = false;
  bool _disposed = false;
  Timer? _timer;

  SyncStatus get status => _status;
  String? get errorMessage => _errorMessage;

  /// Local changes the server has not received yet.
  int get pendingChanges => _pending;

  DateTime? get lastSyncAt => _settings.settings.lastSyncAt;

  void _emit() {
    if (!_disposed) notifyListeners();
  }

  /// Opens the signed-in account's shifts and starts syncing. Call after
  /// sign-in, and at app start when a session was restored.
  Future<void> startSession() async {
    final userId = _auth.user?.id;
    if (userId == null) return;
    _shifts.onLocalChange = schedule;
    _settings.onLocalChange = schedule;
    await _shifts.useAccount(userId);
    _status = SyncStatus.synced;
    _errorMessage = null;
    _emit();
  }

  /// Signs out: stops syncing and clears the screens. Unsynced rows stay on
  /// the phone and are sent the next time this account signs in.
  Future<void> endSession({String? reason}) async {
    _timer?.cancel();
    _shifts.onLocalChange = null;
    _settings.onLocalChange = null;
    _shifts.clearAccount();
    await _settings.clearAccountSettings();
    _status = SyncStatus.synced;
    _errorMessage = null;
    _pending = 0;
    await _auth.signOut(reason: reason);
    _emit();
  }

  /// Number of unsynced changes, for the sign-out warning.
  Future<int> countPending() async {
    final shifts = await _repository.pendingSync();
    return shifts.length + (_settings.settings.rateSynced ? 0 : 1);
  }

  /// Syncs shortly after a burst of changes instead of after each one.
  void schedule() {
    _timer?.cancel();
    _timer = Timer(debounce, syncNow);
  }

  void _onConnectivity(bool online) {
    if (online && _status == SyncStatus.offline) syncNow();
  }

  /// Runs one full sync. Returns true when everything reached the server.
  Future<bool> syncNow() async {
    final token = _auth.token;
    final userId = _auth.user?.id;
    if (token == null || userId == null) return false;
    if (_running) {
      _again = true; // Run once more when the current sync ends.
      return false;
    }
    _running = true;
    _status = SyncStatus.syncing;
    _errorMessage = null;
    _emit();
    var ok = false;
    try {
      await _syncSettings(token);
      final pushedChanges = await _push(token);
      final pulledChanges = await _pull(token, userId);
      if (pushedChanges || pulledChanges) await _shifts.load();
      await _settings.recordSync(DateTime.now());
      _status = SyncStatus.synced;
      ok = true;
    } on ApiException catch (error) {
      _errorMessage = error.message;
      if (error.kind == ApiErrorKind.offline) {
        _status = SyncStatus.offline;
      } else if (error.kind == ApiErrorKind.unauthorized) {
        _running = false;
        await endSession(
            reason: 'Your session has ended. Sign in again to keep syncing.');
        return false;
      } else {
        _status = SyncStatus.failed;
      }
    } catch (_) {
      _status = SyncStatus.failed;
      _errorMessage = 'Sync could not finish. Please retry.';
    } finally {
      _running = false;
    }
    _pending = await _safePendingCount();
    _emit();
    if (_again) {
      _again = false;
      return syncNow();
    }
    return ok;
  }

  Future<int> _safePendingCount() async {
    try {
      return await countPending();
    } catch (_) {
      return _pending;
    }
  }

  Future<void> _syncSettings(String token) async {
    final local = _settings.settings;
    if (!local.rateSynced && local.hasRate) {
      final stored = await _api.putSettings(
          token,
          RemoteSettings(
            hourlyRate: local.hourlyRate,
            currencyCode: local.currencyCode,
            updatedAt: local.rateUpdatedAt,
          ));
      if (stored.updatedAt == local.rateUpdatedAt) {
        await _settings.markRateSynced(local.rateUpdatedAt);
      } else {
        await _settings.applyRemoteRate(stored);
      }
      return;
    }
    final remote = await _api.getSettings(token);
    if (remote.hourlyRate > 0 && remote.updatedAt > local.rateUpdatedAt) {
      await _settings.applyRemoteRate(remote);
    } else if (remote.hourlyRate <= 0 && local.hasRate) {
      // The account has no rate yet but this phone does (set before
      // signing in): give it to the account.
      await _settings.markRatePending();
      await _syncSettings(token);
    }
  }

  /// Returns true if the server answered with a newer version of any shift.
  Future<bool> _push(String token) async {
    var serverWon = false;
    for (final shift in await _repository.pendingSync()) {
      final stored = await _api.putShift(token, shift);
      await _repository.markSynced(shift, stored);
      if (stored.updatedAt.isAfter(shift.updatedAt)) serverWon = true;
    }
    return serverWon;
  }

  /// Returns true if any shift arrived from the server.
  Future<bool> _pull(String token, String userId) async {
    var cursor = await _cursors.read(userId);
    var received = false;
    while (true) {
      final changes = await _api.getShiftChanges(token, cursor);
      for (final shift in changes.shifts) {
        await _repository.applyRemote(shift);
      }
      received = received || changes.shifts.isNotEmpty;
      if (changes.cursor == cursor || changes.shifts.isEmpty) break;
      cursor = changes.cursor;
      await _cursors.write(userId, cursor);
    }
    return received;
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    _connectivity?.cancel();
    super.dispose();
  }
}
