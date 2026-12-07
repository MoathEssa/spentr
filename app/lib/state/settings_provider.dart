import 'package:flutter/material.dart';

import '../core/money.dart';
import '../data/local/settings_store.dart';
import '../data/models/app_settings.dart';
import '../data/remote/spentr_api.dart';

/// Owns the saved hourly rate, currency, and the other [AppSettings] fields.
///
/// Earnings are not cached here. Screens recalculate them from the current
/// rate and each shift's worked duration.
class SettingsProvider extends ChangeNotifier {
  SettingsProvider(this._store);

  final SettingsStore _store;
  AppSettings _settings = const AppSettings();
  bool _loaded = false;
  bool _loading = false;
  bool _saving = false;
  bool _disposed = false;
  String? _errorMessage;
  Future<void> _tail = Future<void>.value();

  /// Called after the user changes the rate or currency, so the sync layer
  /// can push it. Set by [SyncProvider].
  VoidCallback? onLocalChange;

  AppSettings get settings => _settings;
  double get hourlyRate => _settings.hourlyRate;
  String get currencyCode => _settings.currencyCode;
  ThemeMode get themeMode => _settings.themeMode;
  bool get hasRate => _settings.hasRate;
  bool get isLoaded => _loaded;
  bool get isSaving => _saving;
  String? get errorMessage => _errorMessage;

  void _emit() {
    if (!_disposed) notifyListeners();
  }

  Future<T> _enqueue<T>(Future<T> Function() action) {
    final result = _tail.then((_) => action());
    _tail = result.then((_) {}, onError: (_) {});
    return result;
  }

  void clearError() {
    if (_errorMessage == null) return;
    _errorMessage = null;
    _emit();
  }

  Future<void> load() => _enqueue(_load);

  Future<void> _load() async {
    if (_loaded || _loading) return;
    _loading = true;
    _errorMessage = null;
    _emit();
    try {
      _settings = await _store.load();
    } catch (_) {
      _errorMessage = 'Could not load saved settings.';
    } finally {
      _loading = false;
      _loaded = true;
      _emit();
    }
  }

  /// Persists a positive rate and a supported currency. Shift rows are not
  /// rewritten; open screens recompute earnings from this rate.
  Future<bool> saveRate({
    required double hourlyRate,
    required String currencyCode,
  }) {
    return _enqueue(() => _saveRate(hourlyRate, currencyCode));
  }

  Future<bool> _saveRate(double hourlyRate, String currencyCode) async {
    if (_saving) return false;
    if (!hourlyRate.isFinite || hourlyRate <= 0) {
      _errorMessage = 'Hourly rate must be greater than zero.';
      _emit();
      return false;
    }
    if (!isSupportedCurrency(currencyCode)) {
      _errorMessage = 'Choose a currency.';
      _emit();
      return false;
    }
    _saving = true;
    _errorMessage = null;
    _emit();
    try {
      final next = _settings.copyWith(
        hourlyRate: hourlyRate,
        currencyCode: currencyCode,
        rateUpdatedAt: DateTime.now().toUtc().millisecondsSinceEpoch,
        rateSynced: false,
      );
      await _store.save(next);
      _settings = next;
      onLocalChange?.call();
      return true;
    } catch (_) {
      _errorMessage = 'Could not save your settings. Please retry.';
      return false;
    } finally {
      _saving = false;
      _emit();
    }
  }

  /// Adopts the rate and currency stored on the server (a newer change
  /// from another device, or this account's rate after signing in).
  Future<void> applyRemoteRate(RemoteSettings remote) => _enqueue(() async {
        if (!remote.hourlyRate.isFinite || remote.hourlyRate <= 0) return;
        await _persist(_settings.copyWith(
          hourlyRate: remote.hourlyRate,
          currencyCode: isSupportedCurrency(remote.currencyCode)
              ? remote.currencyCode
              : _settings.currencyCode,
          rateUpdatedAt: remote.updatedAt,
          rateSynced: true,
        ));
      });

  /// The server confirmed the rate saved at [updatedAt]. A newer local
  /// change made in the meantime stays pending.
  Future<void> markRateSynced(int updatedAt) => _enqueue(() async {
        if (_settings.rateUpdatedAt != updatedAt) return;
        await _persist(_settings.copyWith(rateSynced: true));
      });

  /// Marks the rate as needing a push, e.g. a rate set before sign-in that
  /// the account does not have yet.
  Future<void> markRatePending() => _enqueue(() async {
        if (!_settings.hasRate) return;
        await _persist(_settings.copyWith(
          rateSynced: false,
          rateUpdatedAt: _settings.rateUpdatedAt > 0
              ? _settings.rateUpdatedAt
              : DateTime.now().toUtc().millisecondsSinceEpoch,
        ));
      });

  Future<void> recordSync(DateTime at) =>
      _enqueue(() => _persist(_settings.copyWith(lastSyncAt: at.toUtc())));

  /// After sign-out: the next account must not inherit this rate.
  Future<void> clearAccountSettings() => _enqueue(() => _persist(AppSettings(
        themeMode: _settings.themeMode,
        notificationsEnabled: _settings.notificationsEnabled,
        appLockEnabled: _settings.appLockEnabled,
      )));

  Future<void> _persist(AppSettings next) async {
    try {
      await _store.save(next);
    } catch (_) {
      // Keep the new values for this session even if the phone could not
      // store them; the next sync or edit will try again.
    }
    _settings = next;
    _emit();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
