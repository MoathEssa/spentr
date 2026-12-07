import 'package:flutter/material.dart';

/// User preferences. Stored in shared_preferences; the rate and currency are
/// also synced through `GET`/`PUT /api/settings`.
class AppSettings {
  const AppSettings({
    this.hourlyRate = 0,
    this.currencyCode = 'SAR',
    this.themeMode = ThemeMode.system,
    this.notificationsEnabled = true,
    this.appLockEnabled = false,
    this.lastSyncAt,
    this.rateUpdatedAt = 0,
    this.rateSynced = true,
  });

  final double hourlyRate;

  /// ISO 4217 code, e.g. `SAR` or `USD`.
  final String currencyCode;

  final ThemeMode themeMode;
  final bool notificationsEnabled;

  /// Optional biometric lock (O2).
  final bool appLockEnabled;

  /// Shown in Settings as "Synced just now"; null before the first sync.
  final DateTime? lastSyncAt;

  /// When the rate or currency last changed on this phone (UTC epoch ms;
  /// 0 = never). Across devices the newer change wins.
  final int rateUpdatedAt;

  /// False until the server has the current rate and currency.
  final bool rateSynced;

  /// False for a new account, which is sent to Rate setup after sign-up.
  bool get hasRate => hourlyRate > 0;

  AppSettings copyWith({
    double? hourlyRate,
    String? currencyCode,
    ThemeMode? themeMode,
    bool? notificationsEnabled,
    bool? appLockEnabled,
    DateTime? lastSyncAt,
    int? rateUpdatedAt,
    bool? rateSynced,
  }) {
    return AppSettings(
      hourlyRate: hourlyRate ?? this.hourlyRate,
      currencyCode: currencyCode ?? this.currencyCode,
      themeMode: themeMode ?? this.themeMode,
      notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
      appLockEnabled: appLockEnabled ?? this.appLockEnabled,
      lastSyncAt: lastSyncAt ?? this.lastSyncAt,
      rateUpdatedAt: rateUpdatedAt ?? this.rateUpdatedAt,
      rateSynced: rateSynced ?? this.rateSynced,
    );
  }
}
