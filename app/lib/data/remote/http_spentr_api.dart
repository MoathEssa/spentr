import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../models/shift.dart';
import '../models/user.dart';
import 'spentr_api.dart';

/// [SpentrApi] over HTTPS/HTTP with JSON bodies and a bearer token.
class HttpSpentrApi implements SpentrApi {
  HttpSpentrApi({
    http.Client? client,
    String baseUrl = ApiConfig.baseUrl,
    // The free hosting tier sleeps when idle; waking it (and the paused
    // database) can take 20-40 s on the first request.
    this.timeout = const Duration(seconds: 45),
  }) : _client = client ?? http.Client(),
       _base = Uri.parse(baseUrl.endsWith('/') ? baseUrl : '$baseUrl/');

  final http.Client _client;
  final Uri _base;
  final Duration timeout;

  @override
  Future<AuthSession> register(String email, String password) async => _session(
    await _send(
      'POST',
      'api/auth/register',
      body: {'email': email, 'password': password},
    ),
  );

  @override
  Future<AuthSession> login(String email, String password) async => _session(
    await _send(
      'POST',
      'api/auth/login',
      body: {'email': email, 'password': password},
    ),
  );

  @override
  Future<RemoteSettings> getSettings(String token) async =>
      _settings(await _send('GET', 'api/settings', token: token));

  @override
  Future<RemoteSettings> putSettings(
    String token,
    RemoteSettings settings,
  ) async => _settings(
    await _send(
      'PUT',
      'api/settings',
      token: token,
      body: {
        'hourlyRate': settings.hourlyRate,
        'currencyCode': settings.currencyCode,
        'updatedAt': settings.updatedAt,
      },
    ),
  );

  @override
  Future<ShiftChanges> getShiftChanges(String token, int since) async {
    final json = await _send('GET', 'api/shifts?since=$since', token: token);
    final shifts = (json['shifts'] as List)
        .map((s) => Shift.fromApi(s as Map<String, Object?>))
        .toList();
    return ShiftChanges(shifts, (json['cursor'] as num).toInt());
  }

  @override
  Future<Shift> putShift(String token, Shift shift) async => Shift.fromApi(
    await _send(
      'PUT',
      'api/shifts/${shift.serverId}',
      token: token,
      body: shift.toApi(),
    ),
  );

  Future<Map<String, Object?>> _send(
    String method,
    String path, {
    String? token,
    Map<String, Object?>? body,
  }) async {
    final request = http.Request(method, _base.resolve(path))
      ..headers['accept'] = 'application/json';
    if (token != null) request.headers['authorization'] = 'Bearer $token';
    if (body != null) {
      request.headers['content-type'] = 'application/json';
      request.body = jsonEncode(body);
    }

    final http.Response response;
    try {
      response = await http.Response.fromStream(
        await _client.send(request).timeout(timeout),
      );
    } on TimeoutException {
      throw const ApiException(
        ApiErrorKind.offline,
        'The Spentr server did not answer. Check your connection and try again.',
      );
    } on SocketException {
      throw const ApiException(
        ApiErrorKind.offline,
        "Can't reach the Spentr server. Check your connection and try again.",
      );
    } on http.ClientException {
      throw const ApiException(
        ApiErrorKind.offline,
        "Can't reach the Spentr server. Check your connection and try again.",
      );
    }

    final decoded = _decode(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return decoded;
    }
    throw _error(response.statusCode, decoded);
  }

  static Map<String, Object?> _decode(String body) {
    if (body.isEmpty) return const {};
    try {
      final value = jsonDecode(body);
      return value is Map<String, Object?> ? value : const {};
    } on FormatException {
      return const {};
    }
  }

  static ApiException _error(int status, Map<String, Object?> problem) {
    final title = problem['title'] as String?;
    switch (status) {
      case 400:
        final errors = <String, String>{};
        final raw = problem['errors'];
        if (raw is Map) {
          raw.forEach((key, value) {
            if (value is List && value.isNotEmpty) {
              errors[key.toString().toLowerCase()] = value.first.toString();
            }
          });
        }
        return ApiException(
          ApiErrorKind.validation,
          errors.values.isNotEmpty
              ? errors.values.first
              : 'Check the details and try again.',
          fieldErrors: errors,
        );
      case 401:
        return ApiException(
          ApiErrorKind.unauthorized,
          title ?? 'Your session has ended. Please sign in again.',
        );
      case 409:
        return ApiException(
          ApiErrorKind.conflict,
          title ?? 'An account with this email already exists.',
        );
      case 429:
        return const ApiException(
          ApiErrorKind.rateLimited,
          'Too many attempts. Wait a minute and try again.',
        );
      default:
        return const ApiException(
          ApiErrorKind.server,
          'The Spentr server had a problem. Please try again later.',
        );
    }
  }

  static AuthSession _session(Map<String, Object?> json) {
    final user = json['user'] as Map<String, Object?>;
    return AuthSession(
      token: json['token'] as String,
      expiresAt: DateTime.fromMillisecondsSinceEpoch(
        (json['expiresAt'] as num).toInt(),
        isUtc: true,
      ),
      user: User(id: user['id'] as String, email: user['email'] as String),
    );
  }

  static RemoteSettings _settings(Map<String, Object?> json) => RemoteSettings(
    hourlyRate: (json['hourlyRate'] as num).toDouble(),
    currencyCode: json['currencyCode'] as String,
    updatedAt: (json['updatedAt'] as num).toInt(),
  );
}
