// Daily reminder: the Settings row, the sheet, the permission answer, the real
// next lesson in the text, and "Clear my data" and sign-out turning it off.
import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:maximus/data/db/app_database.dart';
import 'package:maximus/data/models/catalogue.dart';
import 'package:maximus/data/models/title.dart';
import 'package:maximus/data/sync/sync_dao.dart';
import 'package:maximus/features/reminder/reminder_scheduler.dart';
import 'package:maximus/features/reminder/reminder_sync.dart';
import 'package:maximus/features/reminder/reminder_text.dart';

import '../../app_harness.dart';
import '../../helpers.dart';
import '../s9_settings_test.dart' show openSettings, tapAndSettle, tapRow;

class FakeScheduler implements ReminderScheduler {
  bool allow = true;
  int asked = 0;
  int cancels = 0;
  final scheduled = <({int hour, int minute, String title, String body})>[];

  /// What is set on the phone now.
  ({int hour, int minute, String title, String body})? current;

  @override
  bool get supported => true;

  @override
  Future<bool> requestPermission() async {
    asked++;
    return allow;
  }

  @override
  Future<void> schedule({
    required int hour,
    required int minute,
    required String title,
    required String body,
  }) async {
    current = (hour: hour, minute: minute, title: title, body: body);
    scheduled.add(current!);
  }

  @override
  Future<void> cancel() async {
    cancels++;
    current = null;
  }
}

Lesson _lesson(int minutes) => Lesson(
  id: 't.l01',
  titleId: 't',
  index: 1,
  heading: 'Marathon stops Persia',
  body: '',
  readingMinutes: minutes,
);

Future<(AppHarness, FakeScheduler)> _open(
  WidgetTester tester, {
  bool allow = true,
}) async {
  usePixel8(tester);
  final phone = FakeScheduler()..allow = allow;
  final h = await AppHarness.pump(tester, reminders: phone);
  await openSettings(tester);
  return (h, phone);
}

Future<String?> _stored(WidgetTester tester, AppHarness h) =>
    AppHarness.run(tester, () => h.db.settingsDao.read('reminder_time'));

Future<void> _turnOn(WidgetTester tester) async {
  await tapRow(tester, 'Daily reminder');
  await tapAndSettle(tester, find.text('Remind me at 7 pm'));
}

/// The app as a restart finds it, with the reminder already saved.
Future<(AppHarness, FakeScheduler)> _restart(
  WidgetTester tester,
  String? saved, {
  String? owner,
}) async {
  usePixel8(tester);
  final db = AppDatabase(NativeDatabase.memory());
  if (saved != null) {
    await AppHarness.run(
      tester,
      () => db.settingsDao.write('reminder_time', saved),
    );
  }
  if (owner != null) {
    await AppHarness.run(
      tester,
      () => db.syncDao.setStateValue(SyncStateKeys.userId, owner),
    );
  }
  final phone = FakeScheduler();
  final h = await AppHarness.pump(
    tester,
    db: db,
    reminders: phone,
    sync: owner != null,
  );
  return (h, phone);
}

void main() {
  testWidgets('after a restart it is set again without opening Settings', (
    tester,
  ) async {
    final (h, phone) = await _restart(tester, '08:00');
    expect(phone.current!.hour, 8);
    expect(phone.current!.body, startsWith('Your next lesson takes '));
    expect(phone.asked, 0);
    await h.dispose(tester);
  });

  testWidgets('while off, a start asks and schedules nothing', (tester) async {
    for (final saved in [null, 'off']) {
      final (h, phone) = await _restart(tester, saved);
      expect(phone.asked, 0);
      expect(phone.scheduled, isEmpty);
      await h.dispose(tester);
    }
  });

  testWidgets('coming back to the app sets it again (new time zone)', (
    tester,
  ) async {
    final (h, phone) = await _restart(tester, '08:00');
    final before = phone.scheduled.length;
    for (final s in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }
    await AppHarness.settle(tester);
    expect(phone.scheduled.length, before + 1);
    await h.dispose(tester);
  });

  testWidgets('a new time replaces the old one', (tester) async {
    final (h, phone) = await _open(tester);
    await _turnOn(tester);
    await tapRow(tester, 'Daily reminder');
    await tapAndSettle(tester, find.text('10 pm'));
    await tapAndSettle(tester, find.text('Remind me at 10 pm'));
    expect(await _stored(tester, h), '22:00');
    expect(phone.current!.hour, 22);
    await h.dispose(tester);
  });

  testWidgets('refused, then allowed in the phone settings', (tester) async {
    final (h, phone) = await _open(tester, allow: false);
    await _turnOn(tester);
    phone.allow = true;
    await tapAndSettle(tester, find.text('Remind me at 7 pm'));
    expect(await _stored(tester, h), '19:00');
    expect(phone.current!.hour, 19);
    await h.dispose(tester);
  });

  testWidgets('with every lesson read it says something plain', (tester) async {
    final (h, phone) = await _restart(tester, '08:00');
    final catalogue = await AppHarness.run(
      tester,
      () async => Catalogue.fromJson(
        jsonDecode(await SyncDevSource().catalogueJson())
            as Map<String, dynamic>,
      ),
    );
    for (final t in catalogue.titles) {
      for (var i = 1; i <= t.lessonCount; i++) {
        await AppHarness.run(
          tester,
          () => h.db
              .into(h.db.lessonProgress)
              .insert(
                LessonProgressCompanion.insert(
                  titleId: t.id,
                  lessonId: '${t.id}.l$i',
                  lessonIndex: i,
                  completedAt: Value(DateTime(2026, 12, 1)),
                  lastOpenedAt: DateTime(2026, 12, 1),
                ),
              ),
        );
      }
    }
    await AppHarness.settle(tester);
    expect(phone.current!.title, plainReminder.title);
    expect(phone.current!.body, plainReminder.body);
    await h.dispose(tester);
  });

  testWidgets('another account on this phone does not inherit it', (
    tester,
  ) async {
    final (h, phone) = await _restart(tester, '08:00', owner: 'someone-else');
    await AppHarness.settle(tester);
    expect(await _stored(tester, h), isNull);
    expect(phone.cancels, greaterThan(0));
    expect(phone.current, isNull);
    await h.dispose(tester);
  });

  test('times are read and said plainly', () {
    expect(parseReminderTime('19:00'), (hour: 19, minute: 0));
    for (final no in [null, 'off', '', '25:00', '8']) {
      expect(parseReminderTime(no), isNull, reason: '$no');
    }
    expect(reminderClock((hour: 8, minute: 0)), '8 am');
    expect(reminderClock((hour: 13, minute: 0)), '1 pm');
    expect(reminderClock((hour: 0, minute: 30)), '12:30 am');
  });

  test('the text names the lesson and its own length', () {
    expect(lessonReminder(_lesson(2)), (
      title: 'Marathon stops Persia',
      body: 'Your next lesson takes two minutes.',
    ));
    expect(lessonReminder(_lesson(1)).body, contains('one minute.'));
    expect(lessonReminder(_lesson(0)).body, 'Your next lesson is ready.');
  });

  testWidgets('off until asked for; nothing asks for permission', (
    tester,
  ) async {
    final (h, phone) = await _open(tester);
    await tester.scrollUntilVisible(
      find.text('Daily reminder'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Off'), findsOneWidget);
    expect(phone.asked, 0);
    expect(phone.scheduled, isEmpty);
    await h.dispose(tester);
  });

  testWidgets('turning it on asks, saves and names a real lesson', (
    tester,
  ) async {
    final (h, phone) = await _open(tester);
    await tapRow(tester, 'Daily reminder');
    expect(find.text('When should I remind you?'), findsOneWidget);
    await tapAndSettle(tester, find.text('8 am'));
    await tapAndSettle(tester, find.text('Remind me at 8 am'));

    expect(phone.asked, 1);
    expect(await _stored(tester, h), '08:00');
    expect(phone.current!.hour, 8);
    expect(phone.current!.title, isNot(plainReminder.title));
    expect(phone.current!.body, startsWith('Your next lesson takes '));
    expect(find.text('When should I remind you?'), findsNothing);
    expect(find.text('8 am'), findsOneWidget);
    await h.dispose(tester);
  });

  testWidgets('a no from Android is said, and nothing is saved', (
    tester,
  ) async {
    final (h, phone) = await _open(tester, allow: false);
    await _turnOn(tester);
    expect(find.textContaining('Notifications are off'), findsOneWidget);
    expect(await _stored(tester, h), isNull);
    expect(phone.scheduled, isEmpty);
    await h.dispose(tester);
  });

  testWidgets('No reminders cancels it', (tester) async {
    final (h, phone) = await _open(tester);
    await _turnOn(tester);
    expect(phone.current, isNotNull);
    await tapRow(tester, 'Daily reminder');
    await tapAndSettle(tester, find.text('No reminders'));
    expect(await _stored(tester, h), 'off');
    expect(phone.current, isNull);
    await h.dispose(tester);
  });

  testWidgets('Clear my data turns it off', (tester) async {
    final (h, phone) = await _open(tester);
    await _turnOn(tester);
    await tapRow(tester, 'Clear my data');
    await tapAndSettle(
      tester,
      find.descendant(
        of: find.byType(Dialog),
        matching: find.text('Clear my data'),
      ),
    );
    await AppHarness.settle(tester);
    expect(phone.current, isNull);
    await h.dispose(tester);
  });

  testWidgets('sign-out turns it off', (tester) async {
    final (h, phone) = await _open(tester);
    await _turnOn(tester);
    await tapRow(tester, 'Sign out');
    await tapAndSettle(
      tester,
      find
          .descendant(
            of: find.byType(Dialog),
            matching: find.textContaining(RegExp('^Sign out( anyway)?\$')),
          )
          .last,
    );
    await AppHarness.settle(tester);
    expect(phone.current, isNull);
    await h.dispose(tester);
  });
}
