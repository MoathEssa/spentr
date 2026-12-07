import 'package:flutter/foundation.dart';

import '../data/models/user.dart';
import '../data/remote/spentr_api.dart';
import '../data/remote/token_store.dart';

/// Owns the signed-in account and its token (E6).
///
/// The token is kept in secure storage, so the user stays signed in across
/// launches. A saved session also works offline: the app opens on Home and
/// syncs once the server can be reached.
class AuthProvider extends ChangeNotifier {
  AuthProvider({
    required SpentrApi api,
    required TokenStore tokens,
    DateTime Function()? now,
  })  : _api = api,
        _tokens = tokens,
        _now = now ?? DateTime.now;

  final SpentrApi _api;
  final TokenStore _tokens;
  final DateTime Function() _now;

  AuthSession? _session;
  bool _busy = false;
  bool _disposed = false;
  String? _errorMessage;
  Map<String, String> _fieldErrors = const {};

  User? get user => _session?.user;
  String? get token => _session?.token;
  bool get isSignedIn => _session != null;
  bool get isBusy => _busy;

  /// A message for the whole form (wrong password, offline, email taken…).
  String? get errorMessage => _errorMessage;

  /// Server messages for single fields, keyed `email` / `password`.
  Map<String, String> get fieldErrors => _fieldErrors;

  void _emit() {
    if (!_disposed) notifyListeners();
  }

  /// Reads the saved session at app start. An expired token counts as
  /// signed out.
  Future<void> restore() async {
    final saved = await _tokens.read();
    if (saved != null && saved.isValidAt(_now())) {
      _session = saved;
    } else if (saved != null) {
      await _tokens.clear();
    }
    _emit();
  }

  Future<bool> signIn(String email, String password) =>
      _authenticate(() => _api.login(email.trim(), password));

  Future<bool> register(String email, String password) =>
      _authenticate(() => _api.register(email.trim(), password));

  Future<bool> _authenticate(Future<AuthSession> Function() call) async {
    if (_busy) return false;
    _busy = true;
    _errorMessage = null;
    _fieldErrors = const {};
    _emit();
    try {
      final session = await call();
      await _tokens.write(session);
      _session = session;
      return true;
    } on ApiException catch (error) {
      _errorMessage = error.message;
      _fieldErrors = error.fieldErrors;
      return false;
    } catch (_) {
      _errorMessage = 'Something went wrong. Please try again.';
      return false;
    } finally {
      _busy = false;
      _emit();
    }
  }

  /// Forgets the token. [reason] is shown on the Sign in screen.
  Future<void> signOut({String? reason}) async {
    await _tokens.clear();
    _session = null;
    _errorMessage = reason;
    _fieldErrors = const {};
    _emit();
  }

  void clearError() {
    if (_errorMessage == null && _fieldErrors.isEmpty) return;
    _errorMessage = null;
    _fieldErrors = const {};
    _emit();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
