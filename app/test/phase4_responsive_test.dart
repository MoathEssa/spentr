import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spentr/data/models/app_settings.dart';
import 'package:spentr/data/models/shift.dart';
import 'package:spentr/ui/screens/export_screen.dart';
import 'package:spentr/ui/screens/import_review_screen.dart';
import 'package:spentr/ui/screens/lock_screen.dart';
import 'package:spentr/ui/screens/statistics_screen.dart';
import 'package:spentr/ui/screens/shift_form_screen.dart';

import 'fake_shift_repository.dart';
import 'memory_settings_store.dart';
import 'sign_in_helpers.dart';
import 'test_app.dart';

void _viewport(WidgetTester tester, Size size, double scale) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

Future<void> _reveal(WidgetTester tester, Finder target) async {
  if (target.evaluate().isEmpty) {
    final list = find.byType(ListView).first;
    await tester.scrollUntilVisible(
      target,
      160,
      scrollable: find
          .descendant(of: list, matching: find.byType(Scrollable))
          .first,
      maxScrolls: 30,
    );
  }
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder target) async {
  await _reveal(tester, target);
  await tester.tap(target);
  await tester.pumpAndSettle();
}

void main() {
  const sizes = <String, Size>{
    'small phone': Size(360, 640),
    'large phone': Size(412, 915),
    'tablet': Size(800, 1280),
  };
  for (final entry in sizes.entries) {
    for (final scale in [1.0, 1.3]) {
      testWidgets('${entry.key}, text x$scale: main UI paths do not overflow', (
        tester,
      ) async {
        _viewport(tester, entry.value, scale);
        final repo = FakeShiftRepository();
        final now = DateTime.now();
        final start = DateTime(now.year, now.month, now.day, 9);
        const note = 'A long note for checking the responsive shift layout';
        await repo.insert(
          Shift(
            start: start,
            end: start.add(const Duration(hours: 2)),
            durationMs: const Duration(hours: 2).inMilliseconds,
            note: note,
            tags: const ['A client with a long name', 'A long project label'],
            updatedAt: start,
          ),
        );
        await tester.pumpWidget(
          testApp(
            shiftRepository: repo,
            settingsStore: MemorySettingsStore(
              const AppSettings(hourlyRate: 75),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'Sign in');
        await signIn(tester);
        expect(tester.takeException(), isNull, reason: 'Home top');
        // Bring the calendar and recent-record tiles through the viewport.
        for (var i = 0; i < 3; i++) {
          await tester.drag(find.byType(ListView).first, const Offset(0, -350));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: 'Home scrolled');
        }
        await _tap(
          tester,
          find.widgetWithText(NavigationDestination, 'History'),
        );
        expect(tester.takeException(), isNull, reason: 'History');
        await _tap(tester, find.text(note));
        expect(tester.takeException(), isNull, reason: 'Shift details');
        await _tap(tester, find.text('Edit shift'));
        await _reveal(tester, find.byKey(ShiftFormScreen.saveButtonKey));
        expect(tester.takeException(), isNull, reason: 'Edit form');
        await tester.pageBack();
        await tester.pumpAndSettle();
        await tester.pageBack();
        await tester.pumpAndSettle();
        await _tap(tester, find.byTooltip('Filter shifts'));
        await _reveal(tester, find.text('Apply filters'));
        expect(tester.takeException(), isNull, reason: 'Filters');
        await _tap(tester, find.text('Apply filters'));
        await _tap(
          tester,
          find.widgetWithText(NavigationDestination, 'Statistics'),
        );
        expect(find.text('Not completed'), findsOneWidget);
        expect(tester.takeException(), isNull, reason: 'Statistics');
        await _tap(
          tester,
          find.widgetWithText(NavigationDestination, 'Settings'),
        );
        expect(tester.takeException(), isNull, reason: 'Settings');
        await _tap(tester, find.text('Hourly rate & currency'));
        await _reveal(tester, find.text('Save settings'));
        expect(tester.takeException(), isNull, reason: 'Rate settings');
        await tester.pageBack();
        await tester.pumpAndSettle();
        // Remove the app so periodic display timers are disposed before teardown.
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
      });
    }
  }

  testWidgets('small phone with larger text can show an empty History', (
    tester,
  ) async {
    _viewport(tester, const Size(360, 640), 1.3);
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    await signIn(tester);
    await _tap(tester, find.widgetWithText(NavigationDestination, 'History'));
    expect(find.text('No shifts yet. Add your first shift.'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });

  const optionalScreens = <String, Widget>{
    'Statistics': StatisticsScreen(),
    'Export': ExportScreen(),
    'Import': ImportReviewScreen(),
    'App lock': LockScreen(),
  };
  for (final entry in optionalScreens.entries) {
    testWidgets('${entry.key} is clearly not completed, without fake success', (
      tester,
    ) async {
      _viewport(tester, const Size(360, 640), 1.3);
      await tester.pumpWidget(MaterialApp(home: entry.value));
      await tester.pumpAndSettle();
      expect(find.text('Not completed'), findsOneWidget);
      expect(find.text('Phase 2 placeholder'), findsNothing);
      expect(find.text('Create & share report'), findsNothing);
      expect(find.text('Unlock with biometrics'), findsNothing);
      expect(find.text('Import shifts'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }
}
