import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/routes.dart';
import '../../state/auth_provider.dart';
import '../../state/sync_provider.dart';

/// Sign in and Sign up share one screen; [_isSignUp] switches between them.
///
/// The form is checked on the phone first, then sent to the Spentr Web API
/// (E6). After signing in, the account's shifts and rate are synced before
/// Home opens; offline, the app still opens with what is on the phone.
class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key});

  static const emailFieldKey = Key('sign-in-email');
  static const passwordFieldKey = Key('sign-in-password');
  static const confirmFieldKey = Key('sign-in-confirm');

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  static final _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
  static const _minPasswordLength = 8;

  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _isSignUp = false;
  bool _showPassword = false;

  /// True while the first sync after signing in runs.
  bool _loadingAccount = false;

  /// The hosted API runs on a free tier that sleeps when idle; the first
  /// request can take up to a minute. After a few seconds of waiting the
  /// screen says so, instead of looking frozen.
  static const slowAfter = Duration(seconds: 6);
  Timer? _slowTimer;
  bool _slow = false;

  @override
  void dispose() {
    _slowTimer?.cancel();
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  String? _validateEmail(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return 'Enter your email address.';
    if (!_emailPattern.hasMatch(text)) {
      return 'Enter a valid email, such as name@example.com.';
    }
    return null;
  }

  String? _validatePassword(String? value) {
    final text = value ?? '';
    if (text.isEmpty) return 'Enter your password.';
    if (_isSignUp && text.length < _minPasswordLength) {
      return 'Use at least $_minPasswordLength characters.';
    }
    return null;
  }

  String? _validateConfirm(String? value) {
    if ((value ?? '').isEmpty) return 'Enter the password again.';
    if (value != _password.text) return 'The passwords do not match.';
    return null;
  }

  void _toggleMode() {
    context.read<AuthProvider>().clearError();
    setState(() {
      _isSignUp = !_isSignUp;
      _confirm.clear();
    });
    _formKey.currentState?.reset();
  }

  Future<void> _submit() async {
    FocusManager.instance.primaryFocus?.unfocus();
    if (!_formKey.currentState!.validate()) return;
    final auth = context.read<AuthProvider>();
    final sync = context.read<SyncProvider>();
    final navigator = Navigator.of(context);
    _slowTimer = Timer(slowAfter, () {
      if (mounted) setState(() => _slow = true);
    });
    try {
      final signedIn = _isSignUp
          ? await auth.register(_email.text, _password.text)
          : await auth.signIn(_email.text, _password.text);
      if (!signedIn || !mounted) return;

      setState(() => _loadingAccount = true);
      await sync.startSession();
      await sync.syncNow(); // Offline is fine: the app opens with local data.
      if (!mounted) return;
      setState(() => _loadingAccount = false);
    } finally {
      _slowTimer?.cancel();
      if (mounted && _slow) setState(() => _slow = false);
    }
    // A new account sets its rate first; a returning user goes to Home,
    // which asks for a rate if the account has none yet.
    navigator.pushNamedAndRemoveUntil(
      _isSignUp ? AppRoutes.rateSetup : AppRoutes.home,
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final auth = context.watch<AuthProvider>();
    final busy = auth.isBusy || _loadingAccount;
    final busyLabel = _loadingAccount
        ? 'Loading your shifts…'
        : (_isSignUp ? 'Creating account…' : 'Signing in…');
    return Scaffold(
      appBar: AppBar(
        title: Text(_isSignUp ? 'Create your account' : 'Welcome to Spentr'),
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
            children: [
              Text(
                _isSignUp
                    ? 'Track your shifts and see what your time is worth.'
                    : 'Sign in to keep tracking your time.',
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 24),
              TextFormField(
                key: SignInScreen.emailFieldKey,
                controller: _email,
                enabled: !busy,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.email],
                decoration: const InputDecoration(
                  labelText: 'Email',
                  prefixIcon: Icon(Icons.mail_outline),
                  border: OutlineInputBorder(),
                ),
                validator: _validateEmail,
              ),
              const SizedBox(height: 16),
              TextFormField(
                key: SignInScreen.passwordFieldKey,
                controller: _password,
                enabled: !busy,
                obscureText: !_showPassword,
                textInputAction: _isSignUp
                    ? TextInputAction.next
                    : TextInputAction.done,
                onFieldSubmitted: _isSignUp ? null : (_) => _submit(),
                decoration: InputDecoration(
                  labelText: 'Password',
                  helperText: _isSignUp
                      ? 'At least $_minPasswordLength characters'
                      : null,
                  prefixIcon: const Icon(Icons.lock_outline),
                  border: const OutlineInputBorder(),
                  suffixIcon: IconButton(
                    tooltip: _showPassword ? 'Hide password' : 'Show password',
                    onPressed: () =>
                        setState(() => _showPassword = !_showPassword),
                    icon: Icon(
                      _showPassword
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                    ),
                  ),
                ),
                validator: _validatePassword,
              ),
              if (_isSignUp) ...[
                const SizedBox(height: 16),
                TextFormField(
                  key: SignInScreen.confirmFieldKey,
                  controller: _confirm,
                  enabled: !busy,
                  obscureText: !_showPassword,
                  textInputAction: TextInputAction.done,
                  onFieldSubmitted: (_) => _submit(),
                  decoration: const InputDecoration(
                    labelText: 'Confirm password',
                    prefixIcon: Icon(Icons.lock_outline),
                    border: OutlineInputBorder(),
                  ),
                  validator: _validateConfirm,
                ),
              ],
              if (auth.errorMessage != null) ...[
                const SizedBox(height: 16),
                _ErrorBanner(message: auth.errorMessage!),
              ],
              const SizedBox(height: 24),
              FilledButton.icon(
                onPressed: busy ? null : _submit,
                icon: busy
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Icon(_isSignUp ? Icons.person_add_alt_1 : Icons.login),
                label: Text(
                  busy ? busyLabel : (_isSignUp ? 'Create account' : 'Sign in'),
                ),
              ),
              if (busy && _slow) ...[
                const SizedBox(height: 8),
                Text(
                  'Waking up the server — this can take up to a minute the '
                  'first time.',
                  key: const Key('waking-server'),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
              const SizedBox(height: 8),
              TextButton(
                onPressed: busy ? null : _toggleMode,
                child: Text(
                  _isSignUp
                      ? 'Already registered? Sign in'
                      : 'New to Spentr? Create an account',
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Your shifts are saved on this phone first and synced to your '
                'account, so they are safe if you change phones.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A form-level error from the server (wrong password, offline, …).
class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      liveRegion: true,
      child: Container(
        key: const Key('sign-in-error'),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: scheme.errorContainer,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Icon(Icons.error_outline, color: scheme.onErrorContainer),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                message,
                style: TextStyle(color: scheme.onErrorContainer),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
