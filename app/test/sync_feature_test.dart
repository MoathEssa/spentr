import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spentr/data/models/shift.dart';
import 'package:spentr/data/models/sync_status.dart';
import 'package:spentr/state/auth_provider.dart';
import 'package:spentr/state/settings_provider.dart';
import 'package:spentr/state/shift_provider.dart';
import 'package:spentr/state/sync_provider.dart';
import 'package:spentr/ui/screens/sign_in_screen.dart';

import 'fake_shift_repository.dart';
import 'fake_spentr_api.dart';
import 'memory_settings_store.dart';
import 'sign_in_helpers.dart';
import 'test_app.dart';

/// One phone: its own database and settings, talking to a shared server.
class Phone {
  Phone(this.api) {
    shifts = ShiftProvider(repo);
    auth = AuthProvider(api: api, tokens: MemoryTokenStore());
    sync = SyncProvider(
      api: api,
      auth: auth,
      repository: repo,
      shifts: shifts,
      settings: settings,
      cursors: MemoryCursorStore(),
      // Tests call syncNow() themselves.
      debounce: const Duration(hours: 1),
    );
  }

  final FakeSpentrApi api;
  final repo = FakeShiftRepository();
  final settings = SettingsProvider(MemorySettingsStore());
  late final ShiftProvider shifts;
  late final AuthProvider auth;
  late final SyncProvider sync;

  Future<void> signIn([String email = 'moath@example.com']) async {
    await settings.load();
    expect(await auth.signIn(email, 'password123'), isTrue);
    await sync.startSession();
    await sync.syncNow();
  }

  Future<Shift> record(String note) async {
    final start = DateTime.utc(2026, 12, 1, 9);
    return (await shifts.save(
      Shift(
        start: start,
        end: start.add(const Duration(hours: 2)),
        durationMs: const Duration(hours: 2).inMilliseconds,
        note: note,
        tags: const ['Acme'],
        updatedAt: start,
      ),
    ))!;
  }

  List<String> get notes => [for (final s in shifts.shifts) s.note];
}

/// Makes sure two edits get different update times.
Future<void> tick() => Future<void>.delayed(const Duration(milliseconds: 5));

void main() {
  group('offline-first sync between phones', () {
    test(
      'shifts recorded on one phone appear on another after sign-in',
      () async {
        final api = FakeSpentrApi();
        final first = Phone(api);
        await first.signIn();
        await first.record('Website redesign');
        expect(await first.sync.syncNow(), isTrue);

        final second = Phone(api);
        await second.signIn();

        expect(second.notes, ['Website redesign']);
        expect(second.shifts.shifts.single.isSynced, isTrue);
        expect(api.shiftsOf('moath@example.com'), hasLength(1));
      },
    );

    test(
      'offline changes wait on the phone and sync when online again',
      () async {
        final api = FakeSpentrApi();
        final phone = Phone(api);
        await phone.signIn();

        api.offline = true;
        await phone.record('Offline work');
        expect(await phone.sync.syncNow(), isFalse);
        expect(phone.sync.status, SyncStatus.offline);
        expect(phone.sync.pendingChanges, 1);
        expect(phone.notes, ['Offline work']); // Still usable offline.

        api.offline = false;
        expect(await phone.sync.syncNow(), isTrue);
        expect(phone.sync.status, SyncStatus.synced);
        expect(phone.sync.pendingChanges, 0);
        expect(api.shiftsOf('moath@example.com').single.note, 'Offline work');
      },
    );

    test('an edit and a deletion reach the other phone', () async {
      final api = FakeSpentrApi();
      final first = Phone(api);
      final second = Phone(api);
      await first.signIn();
      final saved = await first.record('Draft note');
      await first.sync.syncNow();
      await second.signIn();
      expect(second.notes, ['Draft note']);

      await tick();
      await first.shifts.save(saved.copyWith(note: 'Final note'));
      await first.sync.syncNow();
      await second.sync.syncNow();
      expect(second.notes, ['Final note']);

      await first.shifts.delete(first.shifts.shifts.single.id!);
      await first.sync.syncNow();
      await second.sync.syncNow();
      expect(second.notes, isEmpty);
    });

    test(
      'when two phones edit the same shift, the newer change wins',
      () async {
        final api = FakeSpentrApi();
        final first = Phone(api);
        final second = Phone(api);
        await first.signIn();
        await first.record('Original');
        await first.sync.syncNow();
        await second.signIn();

        await tick();
        await second.shifts.save(
          second.shifts.shifts.single.copyWith(note: 'Older edit'),
        );
        await tick();
        await first.shifts.save(
          first.shifts.shifts.single.copyWith(note: 'Newer edit'),
        );
        await first.sync.syncNow();
        await second.sync
            .syncNow(); // Its push loses; it takes the server copy.

        expect(api.shiftsOf('moath@example.com').single.note, 'Newer edit');
        expect(second.notes, ['Newer edit']);
        expect(second.sync.pendingChanges, 0);
      },
    );

    test('the hourly rate follows the account to a new phone', () async {
      final api = FakeSpentrApi();
      final first = Phone(api);
      await first.signIn();
      expect(
        await first.settings.saveRate(hourlyRate: 75, currencyCode: 'USD'),
        isTrue,
      );
      await first.sync.syncNow();

      final second = Phone(api);
      await second.signIn();

      expect(second.settings.hourlyRate, 75);
      expect(second.settings.currencyCode, 'USD');
    });

    test('accounts never see each other\'s shifts', () async {
      final api = FakeSpentrApi();
      final moath = Phone(api);
      await moath.signIn('moath@example.com');
      await moath.record('Moath only');
      await moath.sync.syncNow();

      final osama = Phone(api);
      await osama.signIn('osama@example.com');

      expect(osama.notes, isEmpty);
    });

    test('a rejected session signs out with a clear message', () async {
      final api = FakeSpentrApi();
      final phone = Phone(api);
      await phone.signIn();
      await phone.record('Kept on the phone');

      api.rejectTokens = true;
      expect(await phone.sync.syncNow(), isFalse);

      expect(phone.auth.isSignedIn, isFalse);
      expect(phone.auth.errorMessage, contains('session has ended'));
      expect(phone.shifts.shifts, isEmpty); // Screens are cleared …
      expect(phone.repo.records, hasLength(1)); // … the data is not.
    });
  });

  group('sign-in and sync screens', () {
    testWidgets('a slow server shows that it is waking up, then signs in', (
      tester,
    ) async {
      final api = FakeSpentrApi()..authDelay = const Duration(seconds: 20);
      await tester.pumpWidget(testApp(api: api));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(SignInScreen.emailFieldKey),
        'moath@example.com',
      );
      await tester.enterText(
        find.byKey(SignInScreen.passwordFieldKey),
        'password123',
      );
      await tester.tap(find.text('Sign in'));
      await tester.pump(const Duration(seconds: 2));
      expect(find.byKey(const Key('waking-server')), findsNothing);

      await tester.pump(const Duration(seconds: 5));
      expect(find.byKey(const Key('waking-server')), findsOneWidget);
      expect(find.text('Signing in…'), findsOneWidget);

      await tester.pump(const Duration(seconds: 15));
      await tester.pumpAndSettle();
      expect(find.text('Your time, valued.'), findsOneWidget);
      expect(find.byKey(const Key('waking-server')), findsNothing);
    });

    testWidgets('signing out of a restored session returns to Sign in', (
      tester,
    ) async {
      final api = FakeSpentrApi();
      final tokens = MemoryTokenStore()
        ..session = await api.login('moath@example.com', 'password123');
      final auth = AuthProvider(api: api, tokens: tokens);
      await auth.restore(); // As after an app restart.
      await tester.pumpWidget(testApp(api: api, authProvider: auth));
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(NavigationDestination, 'Settings'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('Sign out'), 200);
      await tester.tap(find.text('Sign out'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Sign out'));
      await tester.pumpAndSettle();

      expect(find.text('Welcome to Spentr'), findsOneWidget);
      expect(tokens.session, isNull);
    });

    testWidgets(
      'a saved session opens Home directly, with no way back to Sign in',
      (tester) async {
        final api = FakeSpentrApi();
        final tokens = MemoryTokenStore()
          ..session = await api.login('moath@example.com', 'password123');
        // As in main(): the session is restored before the first frame.
        final auth = AuthProvider(api: api, tokens: tokens);
        await auth.restore();
        await tester.pumpWidget(testApp(api: api, authProvider: auth));
        await tester.pumpAndSettle();

        expect(find.text('Your time, valued.'), findsOneWidget);
        expect(find.byTooltip('Back'), findsNothing);
        expect(find.text('Welcome to Spentr'), findsNothing);
      },
    );
    testWidgets('a wrong password shows a clear error and stays on Sign in', (
      tester,
    ) async {
      final api = FakeSpentrApi(autoRegister: false);
      await api.register('moath@example.com', 'password123');
      await tester.pumpWidget(testApp(api: api));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(SignInScreen.emailFieldKey),
        'moath@example.com',
      );
      await tester.enterText(
        find.byKey(SignInScreen.passwordFieldKey),
        'wrong-password',
      );
      await tester.tap(find.text('Sign in'));
      await tester.pumpAndSettle();

      expect(find.text('Email or password is incorrect.'), findsOneWidget);
      expect(find.text('Welcome to Spentr'), findsOneWidget);
    });

    testWidgets('an existing email cannot be registered again', (tester) async {
      final api = FakeSpentrApi();
      await api.register('taken@example.com', 'password123');
      await tester.pumpWidget(testApp(api: api));
      await tester.pumpAndSettle();

      await tester.tap(find.text('New to Spentr? Create an account'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(SignInScreen.emailFieldKey),
        'taken@example.com',
      );
      await tester.enterText(
        find.byKey(SignInScreen.passwordFieldKey),
        'password123',
      );
      await tester.enterText(
        find.byKey(SignInScreen.confirmFieldKey),
        'password123',
      );
      await tester.tap(find.text('Create account'));
      await tester.pumpAndSettle();

      expect(
        find.text('An account with this email already exists.'),
        findsOneWidget,
      );
      expect(find.text('Create your account'), findsOneWidget);
    });

    testWidgets('signing in without a connection explains the problem', (
      tester,
    ) async {
      final api = FakeSpentrApi()..offline = true;
      await tester.pumpWidget(testApp(api: api));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(SignInScreen.emailFieldKey),
        'moath@example.com',
      );
      await tester.enterText(
        find.byKey(SignInScreen.passwordFieldKey),
        'password123',
      );
      await tester.tap(find.text('Sign in'));
      await tester.pumpAndSettle();

      expect(
        find.textContaining("Can't reach the Spentr server"),
        findsOneWidget,
      );
    });

    testWidgets('Home shows an offline banner with the changes waiting', (
      tester,
    ) async {
      final api = FakeSpentrApi();
      await tester.pumpWidget(testApp(api: api));
      await tester.pumpAndSettle();
      await signIn(tester);

      api.offline = true;
      await tester.tap(find.widgetWithText(NavigationDestination, 'History'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add manual shift'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Save shift'));
      await tester.tap(find.text('Save shift'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 1)); // Debounced sync runs.
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(NavigationDestination, 'Home'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('sync-banner')), findsOneWidget);
      expect(find.text('Offline · 1 change waiting'), findsOneWidget);

      api.offline = false;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('sync-banner')), findsNothing);
      expect(api.shiftsOf('freelancer@example.com'), hasLength(1));
    });

    testWidgets(
      'Settings shows the account and sync; sign out returns to Sign in',
      (tester) async {
        await tester.pumpWidget(testApp());
        await tester.pumpAndSettle();
        await signIn(tester);

        await tester.tap(
          find.widgetWithText(NavigationDestination, 'Settings'),
        );
        await tester.pumpAndSettle();
        expect(find.text('freelancer@example.com'), findsOneWidget);
        expect(
          tester.widget<Text>(find.byKey(const Key('sync-summary'))).data,
          'Synced just now',
        );

        await tester.scrollUntilVisible(find.text('Sign out'), 200);
        await tester.tap(find.text('Sign out'));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(FilledButton, 'Sign out'));
        await tester.pumpAndSettle();
        expect(find.text('Welcome to Spentr'), findsOneWidget);
      },
    );
  });
}
