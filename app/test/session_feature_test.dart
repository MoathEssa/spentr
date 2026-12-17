import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:spentr/data/local/session_store.dart';
import 'package:spentr/data/models/active_session.dart';
import 'package:spentr/data/services/notification_service.dart';
import 'package:spentr/state/auth_provider.dart';
import 'package:spentr/state/session_provider.dart';
import 'package:spentr/state/shift_provider.dart';

import 'fake_shift_repository.dart';
import 'fake_spentr_api.dart';
import 'memory_session.dart';
import 'sign_in_helpers.dart';
import 'test_app.dart';

const user = 'user-1';
final nine = DateTime(2026, 12, 8, 9);

/// One phone: its storage outlives [launch], which starts the app again.
class Phone {
  DateTime now = nine;
  SessionStore store = MemorySessionStore();
  final repo = FakeShiftRepository();
  final notifications = FakeNotificationService();
  late ShiftProvider shifts;

  MemorySessionStore get memory => store as MemorySessionStore;

  Future<SessionProvider> launch({String? userId = user}) async {
    shifts = ShiftProvider(repo);
    final provider = SessionProvider(
      store: store,
      shifts: shifts,
      notifications: notifications,
      now: () => now,
    );
    addTearDown(provider.dispose);
    await provider.useAccount(userId);
    await shifts.load();
    await pumpEventQueue();
    return provider;
  }

  void wait(Duration time) => now = now.add(time);
}

void main() {
  group('session survives a restart', () {
    test('a running shift keeps counting while the app is closed', () async {
      final phone = Phone();
      await (await phone.launch()).start();
      phone.wait(const Duration(hours: 1, minutes: 23, seconds: 45));

      final restarted = await phone.launch();
      expect(restarted.session!.isRunning, isTrue);
      expect(restarted.session!.start, nine);
      expect(
        restarted.worked,
        const Duration(hours: 1, minutes: 23, seconds: 45),
      );
    });

    test('a paused shift stays paused, then continues', () async {
      final phone = Phone();
      final first = await phone.launch();
      await first.start();
      phone.wait(const Duration(minutes: 30));
      await first.pause();
      phone.wait(const Duration(hours: 8));

      final restarted = await phone.launch();
      expect(restarted.session!.isRunning, isFalse);
      expect(restarted.worked, const Duration(minutes: 30));

      await restarted.resume();
      phone.wait(const Duration(minutes: 15));
      expect(restarted.worked, const Duration(minutes: 45));
    });

    test('shared_preferences keeps every field, per account', () async {
      SharedPreferences.setMockInitialValues({});
      final phone = Phone()..store = SharedPreferencesSessionStore();
      final first = await phone.launch();
      await first.start();
      await first.updateDetails(
        note: 'Homepage',
        client: 'Acme',
        project: 'Website',
      );

      final restored = (await phone.launch()).session!;
      expect(restored.id, first.session!.id);
      expect(restored.note, 'Homepage');
      expect(restored.client, 'Acme');
      expect(restored.project, 'Website');
      expect((await phone.launch(userId: 'user-2')).session, isNull);
    });

    test('a damaged saved session is ignored', () async {
      SharedPreferences.setMockInitialValues({'session.active.$user': '{oops'});
      final phone = Phone()..store = SharedPreferencesSessionStore();
      expect((await phone.launch()).session, isNull);
    });
  });

  group('session rules', () {
    test('pausing or continuing twice does not change the time', () async {
      final phone = Phone();
      final provider = await phone.launch();
      await provider.start();
      phone.wait(const Duration(minutes: 10));
      await provider.pause();
      phone.wait(const Duration(minutes: 10));
      await provider.pause();
      expect(provider.worked, const Duration(minutes: 10));
      await provider.resume();
      phone.wait(const Duration(minutes: 5));
      await provider.resume();
      expect(provider.worked, const Duration(minutes: 15));
    });

    test('a phone clock moved backwards never gives negative time', () async {
      final phone = Phone();
      final provider = await phone.launch();
      await provider.start();
      phone.wait(const Duration(hours: -2));
      expect(provider.worked, Duration.zero);
      expect((await provider.finish())!.durationMs, 0);
    });

    test('starting again keeps the open shift', () async {
      final phone = Phone();
      final provider = await phone.launch();
      await provider.start();
      final id = provider.session!.id;
      phone.wait(const Duration(minutes: 5));
      await provider.start();
      expect(provider.session!.id, id);
      expect(provider.worked, const Duration(minutes: 5));
    });

    test('signing out hides the shift and keeps it for that account', () async {
      final phone = Phone();
      final provider = await phone.launch();
      await provider.start();
      await provider.useAccount(null);
      expect(provider.session, isNull);
      expect(phone.notifications.shown, isNull);
      await provider.useAccount('user-2');
      expect(provider.session, isNull);
      await provider.useAccount(user);
      expect(provider.session, isNotNull);
    });

    test('client and project become tags; commas separate tags', () {
      ActiveSession session(String client, String project) => ActiveSession(
        start: nine,
        status: SessionStatus.paused,
        client: client,
        project: project,
      );
      expect(session(' Acme ', 'Website').tags, ['Acme', 'Website']);
      expect(session('', 'Website').tags, ['Website']);
      expect(session('Acme, VIP', 'Acme').tags, ['Acme', 'VIP']);
      expect(session('', ' ').tags, isEmpty);
      // The server rejects a shift with more than 20 tags.
      final many = List.generate(25, (i) => '$i').join(',');
      expect(session(many, 'Website').tags, hasLength(20));
    });

    test('a failed write is reported and the timer keeps working', () async {
      final phone = Phone();
      phone.memory.failWrites = true;
      final provider = await phone.launch();
      await provider.start();
      await provider.refresh(); // As when the user comes back to the app.
      phone.wait(const Duration(minutes: 5));
      expect(provider.storeFailed, isTrue);
      expect(provider.worked, const Duration(minutes: 5));
      phone.memory.failWrites = false;
      await provider.pause();
      expect(provider.storeFailed, isFalse);
    });
  });

  group('finish and cancel', () {
    test(
      'finish saves worked time, note and tags, and clears the session',
      () async {
        final phone = Phone();
        final provider = await phone.launch();
        await provider.start();
        await provider.updateDetails(
          note: ' Homepage ',
          client: 'Acme',
          project: 'Website',
        );
        phone.wait(const Duration(hours: 1));
        await provider.pause();
        phone.wait(const Duration(minutes: 30));
        var syncs = 0;
        phone.shifts.onLocalChange = () => syncs++;

        final saved = (await provider.finish())!;
        expect(saved.start, nine.toUtc());
        expect(saved.end, nine.add(const Duration(minutes: 90)).toUtc());
        expect(saved.duration, const Duration(hours: 1));
        expect(saved.note, 'Homepage');
        expect(saved.tags, ['Acme', 'Website']);
        expect(saved.isSynced, isFalse);
        expect(syncs, 1); // ShiftProvider told the sync layer.
        expect(provider.session, isNull);
        expect(phone.memory.saved, isEmpty);
        await pumpEventQueue();
        expect(phone.notifications.shown, isNull);
        expect((await phone.launch()).session, isNull);
      },
    );

    test('cancel clears the session and saves no shift', () async {
      final phone = Phone();
      final provider = await phone.launch();
      await provider.start();
      expect(await provider.cancel(), isTrue);
      await pumpEventQueue();
      expect(provider.session, isNull);
      expect(phone.memory.saved, isEmpty);
      expect(phone.repo.records, isEmpty);
      expect(phone.notifications.shown, isNull);
      expect((await phone.launch()).session, isNull);
    });

    test('finishing twice saves one shift', () async {
      final phone = Phone();
      final provider = await phone.launch();
      await provider.start();
      phone.wait(const Duration(minutes: 5));
      final results = await Future.wait([provider.finish(), provider.finish()]);
      expect(results.nonNulls, hasLength(1));
      expect(await provider.finish(), isNull);
      expect(phone.repo.records, hasLength(1));
    });

    test('switching account during finish leaves the other shift alone', () async {
      final phone = Phone();
      final provider = await phone.launch(userId: 'user-2');
      await provider.start();
      await provider.useAccount(user);
      await provider.start();
      phone.wait(const Duration(minutes: 5));
      // Switches as soon as the shift is saved, before the session is cleared.
      phone.shifts.onLocalChange = () => provider.useAccount('user-2');
      expect(await provider.finish(), isNotNull);
      await pumpEventQueue();
      expect(phone.memory.saved.keys, ['user-2']);
      expect(provider.session, isNotNull);
    });

    test('a failed save keeps the shift open for another try', () async {
      final phone = Phone();
      final provider = await phone.launch();
      await provider.start();
      phone.wait(const Duration(minutes: 5));
      phone.repo.failWrites = true;
      expect(await provider.finish(), isNull);
      expect(provider.session, isNotNull);
      expect((await phone.launch()).session, isNotNull);

      phone.repo.failWrites = false;
      expect(await provider.finish(), isNotNull);
    });

    test('killed between saving and clearing: no second shift', () async {
      final phone = Phone();
      final provider = await phone.launch();
      await provider.start();
      phone.wait(const Duration(minutes: 5));
      phone.memory.failClears = true; // The app dies before the clear.
      await provider.finish();
      expect(phone.memory.saved, isNotEmpty);

      phone.memory.failClears = false;
      final restarted = await phone.launch();
      expect(restarted.session, isNull);
      expect(phone.memory.saved, isEmpty);
      expect(phone.repo.records, hasLength(1));
    });
  });

  group('notification', () {
    test('follows the session', () async {
      final phone = Phone();
      final provider = await phone.launch();
      await provider.start();
      await pumpEventQueue();
      expect(phone.notifications.permissionRequests, 1);
      expect(phone.notifications.shown!.isRunning, isTrue);
      await provider.pause();
      await pumpEventQueue();
      expect(phone.notifications.shown!.isRunning, isFalse);
      await provider.resume();
      await pumpEventQueue();
      expect(phone.notifications.shown!.isRunning, isTrue);
    });

    test(
      'Pause and Continue change the stored session; the app reads it',
      () async {
        final phone = Phone();
        final provider = await phone.launch();
        await provider.start();
        Future<void> tap(String action) => applyNotificationAction(
          actionId: action,
          userId: user,
          store: phone.store,
          notifications: phone.notifications,
          now: phone.now,
        );

        phone.wait(const Duration(minutes: 20));
        await tap('pause');
        phone.wait(const Duration(hours: 1));
        await provider.refresh();
        expect(provider.session!.isRunning, isFalse);
        expect(provider.worked, const Duration(minutes: 20));

        await tap('continue');
        phone.wait(const Duration(minutes: 10));
        // The app was killed meanwhile.
        expect((await phone.launch()).worked, const Duration(minutes: 30));
      },
    );

    test(
      'an action after the shift was closed only removes the notification',
      () async {
        final phone = Phone();
        phone.notifications.shown = ActiveSession(
          start: nine,
          status: SessionStatus.paused,
        );
        await applyNotificationAction(
          actionId: 'continue',
          userId: user,
          store: phone.store,
          notifications: phone.notifications,
          now: nine,
        );
        expect(phone.notifications.shown, isNull);
        expect(phone.memory.saved, isEmpty);
      },
    );
  });

  group('screens', () {
    /// The app as main() starts it, already signed in.
    Future<void> openApp(
      WidgetTester tester, {
      required MemorySessionStore store,
      FakeNotificationService? notifications,
      FakeShiftRepository? repo,
    }) async {
      final api = FakeSpentrApi();
      final tokens = MemoryTokenStore()
        ..session = await api.login('freelancer@example.com', 'password123');
      final auth = AuthProvider(api: api, tokens: tokens);
      await auth.restore();
      addTearDown(auth.dispose);
      await tester.pumpWidget(
        testApp(
          api: api,
          authProvider: auth,
          sessionStore: store,
          notifications: notifications,
          shiftRepository: repo,
        ),
      );
      await tester.pumpAndSettle();
    }

    Future<void> restartApp(
      WidgetTester tester, {
      required MemorySessionStore store,
    }) async {
      await tester.pumpWidget(const SizedBox.shrink());
      await openApp(tester, store: store);
    }

    testWidgets('Home offers Start shift and no Resume when nothing is open', (
      tester,
    ) async {
      await tester.pumpWidget(testApp());
      await tester.pumpAndSettle();
      await signIn(tester);
      expect(find.text('Start shift'), findsOneWidget);
      expect(find.textContaining('Resume shift'), findsNothing);
    });

    testWidgets(
      'after a restart Home resumes the same shift with its details',
      (tester) async {
        final store = MemorySessionStore();
        await openApp(tester, store: store);
        await tester.tap(find.text('Start shift'));
        await tester.pumpAndSettle();
        await tester.enterText(find.byKey(const Key('timer-client')), 'Acme');
        await tester.ensureVisible(find.byKey(const Key('timer-project')));
        await tester.enterText(
          find.byKey(const Key('timer-project')),
          'Website',
        );
        await tester.ensureVisible(find.byKey(const Key('timer-note')));
        await tester.enterText(find.byKey(const Key('timer-note')), 'Homepage');
        await tester.tap(find.text('Pause shift'));
        await tester.pumpAndSettle();
        // Make the paused time recognisable.
        final userId = store.saved.keys.single;
        store.saved[userId]!['accumulatedMs'] = const Duration(
          hours: 1,
          minutes: 23,
          seconds: 45,
        ).inMilliseconds;

        await restartApp(tester, store: store);
        expect(find.text('Start shift'), findsNothing);
        await tester.tap(find.text('Resume shift · 01:23:45'));
        await tester.pumpAndSettle();
        expect(find.text('Paused'), findsOneWidget);
        expect(find.text('01:23:45'), findsOneWidget);
        expect(find.text('Acme'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text('Homepage'),
          100,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('Website'), findsOneWidget);
      },
    );

    testWidgets('Back keeps the shift open; Cancel brings Start shift back', (
      tester,
    ) async {
      final store = MemorySessionStore();
      final repo = FakeShiftRepository();
      await openApp(tester, store: store, repo: repo);
      await tester.tap(find.text('Start shift'));
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('Resume shift'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel shift'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Discard shift'));
      await tester.pumpAndSettle();
      expect(find.text('Start shift'), findsOneWidget);
      expect(store.saved, isEmpty);
      expect(repo.records, isEmpty);
    });

    testWidgets('without permission the timer says so and still works', (
      tester,
    ) async {
      final notifications = FakeNotificationService(allowed: false);
      await openApp(
        tester,
        store: MemorySessionStore(),
        notifications: notifications,
      );
      await tester.tap(find.text('Start shift'));
      await tester.pumpAndSettle();
      expect(find.text('Notifications are off'), findsOneWidget);
      expect(notifications.shown, isNull);
      await tester.tap(find.text('Pause shift'));
      await tester.pumpAndSettle();
      expect(find.text('Paused'), findsOneWidget);

      // Allowed in the phone's settings, then back to the app.
      notifications.allowed = true;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(find.text('Notifications are off'), findsNothing);
      expect(notifications.shown, isNotNull);
    });

    testWidgets(
      'Open timer shows the open shift once, and nothing when closed',
      (tester) async {
        final notifications = FakeNotificationService();
        await openApp(
          tester,
          store: MemorySessionStore(),
          notifications: notifications,
        );
        notifications.openTimer!();
        await tester.pumpAndSettle();
        expect(find.text('Current shift'), findsNothing);

        await tester.tap(find.text('Start shift'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Finish shift'));
        await tester.pumpAndSettle();
        notifications.openTimer!(); // Closes the dialog, stays on the timer.
        await tester.pumpAndSettle();
        expect(find.text('Ready to finish?'), findsNothing);
        await tester.pageBack();
        await tester.pumpAndSettle();
        expect(find.text('Your time, valued.'), findsOneWidget);

        notifications.openTimer!();
        await tester.pumpAndSettle();
        expect(find.text('Current shift'), findsOneWidget);
      },
    );

    testWidgets('the timer fits a 360x640 phone with the keyboard open', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await openApp(tester, store: MemorySessionStore());
      await tester.ensureVisible(find.text('Start shift'));
      await tester.tap(find.text('Start shift'));
      await tester.pumpAndSettle();
      expect(find.text('Finish shift'), findsOneWidget);
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Finish shift'), findsNothing);
    });
  });
}
