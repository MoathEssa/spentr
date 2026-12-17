import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/routes.dart';
import 'core/theme/app_theme.dart';
import 'data/local/session_store.dart';
import 'data/local/settings_store.dart';
import 'data/local/sqlite_shift_repository.dart';
import 'data/local/sync_cursor_store.dart';
import 'data/remote/http_spentr_api.dart';
import 'data/remote/spentr_api.dart';
import 'data/remote/token_store.dart';
import 'data/repositories/shift_repository.dart';
import 'data/services/notification_service.dart';
import 'state/auth_provider.dart';
import 'state/session_provider.dart';
import 'state/settings_provider.dart';
import 'state/shift_provider.dart';
import 'state/sync_provider.dart';

class SpentrApp extends StatefulWidget {
  const SpentrApp({
    super.key,
    this.shiftRepository,
    this.settingsStore,
    this.settingsProvider,
    this.api,
    this.tokenStore,
    this.cursorStore,
    this.authProvider,
    this.connectivity,
    this.sessionStore,
    this.notifications,
  });

  // Tests inject in-memory fakes. The real app uses SQLite,
  // shared_preferences, secure storage and the HTTP API.
  final ShiftRepository? shiftRepository;
  final SettingsStore? settingsStore;

  /// Set when settings were loaded before [runApp].
  final SettingsProvider? settingsProvider;
  final SpentrApi? api;
  final TokenStore? tokenStore;
  final SyncCursorStore? cursorStore;

  /// Set when the saved session was restored before [runApp].
  final AuthProvider? authProvider;

  /// `true` whenever the phone has a network connection.
  final Stream<bool>? connectivity;

  /// Where the open shift is kept (E1), and its ongoing notification.
  final SessionStore? sessionStore;
  final NotificationService? notifications;

  @override
  State<SpentrApp> createState() => _SpentrAppState();
}

class _SpentrAppState extends State<SpentrApp> with WidgetsBindingObserver {
  late final SpentrApi _api = widget.api ?? HttpSpentrApi();
  late final ShiftRepository _repository =
      widget.shiftRepository ?? SqliteShiftRepository();
  late final SettingsProvider _settings =
      widget.settingsProvider ??
      (SettingsProvider(
        widget.settingsStore ?? SharedPreferencesSettingsStore(),
      )..load());
  late final AuthProvider _auth =
      widget.authProvider ??
      (AuthProvider(api: _api, tokens: widget.tokenStore ?? SecureTokenStore())
        ..restore());
  late final ShiftProvider _shifts = ShiftProvider(_repository);
  late final SyncProvider _sync = SyncProvider(
    api: _api,
    auth: _auth,
    repository: _repository,
    shifts: _shifts,
    settings: _settings,
    cursors: widget.cursorStore ?? SharedPreferencesCursorStore(),
    connectivity: widget.connectivity ?? _deviceConnectivity(),
  );
  late final SessionProvider _session = SessionProvider(
    store: widget.sessionStore ?? SharedPreferencesSessionStore(),
    shifts: _shifts,
    notifications: widget.notifications ?? LocalNotificationService(),
  );
  String? _sessionUserId;

  /// Initial route, chosen once from the restored session.
  late final String _initialRoute = _auth.isSignedIn
      ? AppRoutes.home
      : AppRoutes.signIn;

  @override
  void initState() {
    super.initState();
    if (_auth.isSignedIn) {
      _sync.startSession().then((_) => _sync.syncNow());
    }
    WidgetsBinding.instance.addObserver(this);
    _auth.addListener(_followAccount);
    _sessionUserId = _auth.user?.id;
    _session.useAccount(_sessionUserId);
  }

  /// Each account has its own open shift.
  void _followAccount() {
    final userId = _auth.user?.id;
    if (userId == _sessionUserId) return;
    _sessionUserId = userId;
    _session.useAccount(userId);
  }

  /// The notification or the phone's settings may have changed meanwhile.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _session.refresh();
  }

  static Stream<bool>? _deviceConnectivity() {
    try {
      return Connectivity().onConnectivityChanged.map(
        (results) => results.any((result) => result != ConnectivityResult.none),
      );
    } catch (_) {
      return null; // No plugin (tests): sync still runs on other triggers.
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _auth.removeListener(_followAccount);
    _session.dispose();
    _sync.dispose();
    _shifts.dispose();
    if (widget.authProvider == null) _auth.dispose();
    if (widget.settingsProvider == null) _settings.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<SettingsProvider>.value(value: _settings),
        ChangeNotifierProvider<AuthProvider>.value(value: _auth),
        ChangeNotifierProvider<ShiftProvider>.value(value: _shifts),
        ChangeNotifierProvider<SyncProvider>.value(value: _sync),
        ChangeNotifierProvider<SessionProvider>.value(value: _session),
      ],
      child: _ThemedSpentrApp(initialRoute: _initialRoute),
    );
  }
}

class _ThemedSpentrApp extends StatefulWidget {
  const _ThemedSpentrApp({required this.initialRoute});

  final String initialRoute;

  @override
  State<_ThemedSpentrApp> createState() => _ThemedSpentrAppState();
}

class _ThemedSpentrAppState extends State<_ThemedSpentrApp> {
  final _navigator = GlobalKey<NavigatorState>();
  late final AuthProvider _auth = context.read<AuthProvider>();

  /// Read once at start. (As a lazy `late` field it was first read at
  /// sign-out, after the session had already ended, so signing out of a
  /// restored session left the user on Settings.)
  late bool _wasSignedIn;

  @override
  void initState() {
    super.initState();
    _wasSignedIn = _auth.isSignedIn;
    _auth.addListener(_onAuthChanged);
    context.read<SessionProvider>().listenToNotifications(
      onOpenTimer: _openTimer,
    );
  }

  /// Opens the timer from its notification, on top of the current screen.
  /// Closes an open dialog or sheet first; if the timer is already showing,
  /// there is nothing more to do.
  void _openTimer() {
    final navigator = _navigator.currentState;
    if (navigator == null) return;
    var onTimer = false;
    navigator.popUntil((route) {
      if (route is PopupRoute) return false;
      onTimer = route.settings.name == AppRoutes.timer;
      return true;
    });
    if (!onTimer) navigator.pushNamed(AppRoutes.timer);
  }

  /// Sign-out (by the user, or because the session expired) returns to the
  /// Sign in screen from wherever the user is.
  void _onAuthChanged() {
    final signedIn = _auth.isSignedIn;
    if (_wasSignedIn && !signedIn) {
      _navigator.currentState?.pushNamedAndRemoveUntil(
        AppRoutes.signIn,
        (_) => false,
      );
    }
    _wasSignedIn = signedIn;
  }

  @override
  void dispose() {
    _auth.removeListener(_onAuthChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final themeMode = context.watch<SettingsProvider>().themeMode;
    return MaterialApp(
      navigatorKey: _navigator,
      title: 'Spentr',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: themeMode,
      initialRoute: widget.initialRoute,
      // Start with exactly one screen. By default a start route such as
      // "/home" also puts "/" (Sign in) underneath it, so Back would leave
      // Home for Sign in while the user is still signed in.
      onGenerateInitialRoutes: (name) => [
        AppRoutes.onGenerateRoute(RouteSettings(name: name))!,
      ],
      onGenerateRoute: AppRoutes.onGenerateRoute,
    );
  }
}
