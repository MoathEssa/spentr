import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spentr/data/models/app_settings.dart';
import 'package:spentr/data/models/shift.dart';
import 'package:spentr/ui/screens/shift_form_screen.dart';

import 'fake_shift_repository.dart';
import 'memory_settings_store.dart';
import 'sign_in_helpers.dart';
import 'test_app.dart';

Future<FakeShiftRepository> _openRecord(WidgetTester tester) async {
  tester.view.physicalSize = const Size(800, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final repo = FakeShiftRepository();
  final start = DateTime(2026, 11, 15, 9);
  await repo.insert(
    Shift(
      start: start,
      end: start.add(const Duration(hours: 2)),
      durationMs: const Duration(hours: 2).inMilliseconds,
      note: 'Part 3 review record',
      tags: const ['Acme'],
      updatedAt: start,
    ),
  );
  await tester.pumpWidget(
    testApp(
      shiftRepository: repo,
      settingsStore: MemorySettingsStore(const AppSettings(hourlyRate: 75)),
    ),
  );
  await tester.pumpAndSettle();
  await signIn(tester);
  await tester.tap(find.widgetWithText(NavigationDestination, 'History'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Part 3 review record'));
  await tester.pumpAndSettle();
  return repo;
}

Future<void> _tapVisible(WidgetTester tester, Finder target) async {
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('editing a shift saves the note and refreshes History', (
    tester,
  ) async {
    final repo = await _openRecord(tester);
    final originalId = repo.records.single.id;
    await _tapVisible(tester, find.text('Edit shift'));
    await tester.enterText(
      find.byKey(ShiftFormScreen.noteFieldKey),
      'Reviewed and corrected',
    );
    await _tapVisible(tester, find.byKey(ShiftFormScreen.saveButtonKey));
    expect(repo.records.single.id, originalId);
    expect(repo.records.single.note, 'Reviewed and corrected');
    expect(find.text('Shift details'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Reviewed and corrected'), findsOneWidget);
    expect(find.text('Part 3 review record'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('delete can be cancelled, then confirmed as a soft delete', (
    tester,
  ) async {
    final repo = await _openRecord(tester);
    await _tapVisible(tester, find.widgetWithText(TextButton, 'Delete shift'));
    await tester.tap(find.text('Go back'));
    await tester.pumpAndSettle();
    expect(repo.records.single.isDeleted, isFalse);
    expect(find.text('Shift details'), findsOneWidget);
    await _tapVisible(tester, find.widgetWithText(TextButton, 'Delete shift'));
    await tester.tap(find.widgetWithText(FilledButton, 'Delete shift'));
    await tester.pumpAndSettle();
    expect(repo.records.single.isDeleted, isTrue);
    expect(find.text('Shift details'), findsNothing);
    expect(find.text('No shifts yet. Add your first shift.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('an end date/time before the start is rejected without writing', (
    tester,
  ) async {
    final repo = await _openRecord(tester);
    final original = repo.records.single;
    await _tapVisible(tester, find.text('Edit shift'));
    await _tapVisible(tester, find.byKey(ShiftFormScreen.endButtonKey));
    // The record ends on 15 November. Choose the 14th, preserving its time.
    await tester.tap(
      find
          .descendant(
            of: find.byType(DatePickerDialog),
            matching: find.text('14'),
          )
          .last,
    );
    await tester.tap(find.text('OK').last);
    await tester.pumpAndSettle();
    expect(find.byType(TimePickerDialog), findsOneWidget);
    await tester.tap(find.text('OK').last);
    await tester.pumpAndSettle();
    await _tapVisible(tester, find.byKey(ShiftFormScreen.saveButtonKey));
    expect(
      find.text('End must follow start and allow for the recorded pause.'),
      findsOneWidget,
    );
    expect(find.text('Edit shift'), findsOneWidget);
    expect(repo.records, hasLength(1));
    expect(repo.records.single.start, original.start);
    expect(repo.records.single.end, original.end);
    expect(repo.records.single.durationMs, original.durationMs);
    expect(tester.takeException(), isNull);
  });
}
