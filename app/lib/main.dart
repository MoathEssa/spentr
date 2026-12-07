import 'package:flutter/material.dart';

import 'app.dart';
import 'data/local/settings_store.dart';
import 'data/remote/http_spentr_api.dart';
import 'data/remote/token_store.dart';
import 'state/auth_provider.dart';
import 'state/settings_provider.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Settings and the saved session are read before the first frame, so the
  // app opens directly on Home (signed in) or Sign in (signed out).
  final api = HttpSpentrApi();
  final settings = SettingsProvider(SharedPreferencesSettingsStore());
  final auth = AuthProvider(api: api, tokens: SecureTokenStore());
  await Future.wait([settings.load(), auth.restore()]);
  runApp(SpentrApp(api: api, settingsProvider: settings, authProvider: auth));
}
