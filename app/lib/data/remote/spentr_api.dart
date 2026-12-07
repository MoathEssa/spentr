import '../models/shift.dart';
import '../models/user.dart';

/// Where the app finds the Spentr Web API.
///
/// The default is the hosted API on Azure App Service (free tier), so the app
/// works with no local server. To use a local API instead, run it and start
/// the app with `--dart-define=SPENTR_API_URL=http://127.0.0.1:5080` after
/// `adb reverse tcp:5080 tcp:5080` (see backend/README.md).
abstract final class ApiConfig {
  static const baseUrl = String.fromEnvironment(
    'SPENTR_API_URL',
    defaultValue: 'https://spentr-api-e982fd.azurewebsites.net',
  );
}

enum ApiErrorKind {
  /// No connection, or the server could not be reached in time.
  offline,

  /// Wrong email/password, or the saved session is no longer valid.
  unauthorized,

  /// The email is already registered.
  conflict,

  /// The server rejected the input; see [ApiException.fieldErrors].
  validation,

  /// Too many attempts in a short time.
  rateLimited,

  /// Any other server failure.
  server,
}

class ApiException implements Exception {
  const ApiException(this.kind, this.message, {this.fieldErrors = const {}});

  final ApiErrorKind kind;

  /// A sentence that can be shown to the user as it is.
  final String message;

  /// Server validation errors by field name, e.g. `{'email': '...'}`.
  final Map<String, String> fieldErrors;

  @override
  String toString() => 'ApiException($kind, $message)';
}

/// A signed-in session returned by register / login.
class AuthSession {
  const AuthSession({
    required this.token,
    required this.expiresAt,
    required this.user,
  });

  final String token;
  final DateTime expiresAt;
  final User user;

  bool isValidAt(DateTime now) => now.isBefore(expiresAt);

  Map<String, Object?> toJson() => {
        'token': token,
        'expiresAt': expiresAt.toUtc().millisecondsSinceEpoch,
        'user': {'id': user.id, 'email': user.email},
      };

  factory AuthSession.fromJson(Map<String, Object?> json) {
    final user = json['user'] as Map<String, Object?>;
    return AuthSession(
      token: json['token'] as String,
      expiresAt: DateTime.fromMillisecondsSinceEpoch(
          (json['expiresAt'] as num).toInt(),
          isUtc: true),
      user: User(id: user['id'] as String, email: user['email'] as String),
    );
  }
}

/// The account's synced settings.
class RemoteSettings {
  const RemoteSettings({
    required this.hourlyRate,
    required this.currencyCode,
    required this.updatedAt,
  });

  final double hourlyRate;
  final String currencyCode;

  /// When a device last changed them (UTC epoch ms); 0 = never set.
  final int updatedAt;
}

/// Shifts the server stored after a cursor, and the cursor to send next.
class ShiftChanges {
  const ShiftChanges(this.shifts, this.cursor);
  final List<Shift> shifts;
  final int cursor;
}

/// The Web API as the app uses it. The real implementation is
/// [HttpSpentrApi]; tests use an in-memory fake.
abstract class SpentrApi {
  Future<AuthSession> register(String email, String password);
  Future<AuthSession> login(String email, String password);
  Future<RemoteSettings> getSettings(String token);
  Future<RemoteSettings> putSettings(String token, RemoteSettings settings);
  Future<ShiftChanges> getShiftChanges(String token, int since);

  /// Creates, updates or deletes one shift (by its [Shift.serverId]) and
  /// returns the server's copy, which is the newer of the two.
  Future<Shift> putShift(String token, Shift shift);
}
