// What the weekly test and recall tests share: a week of reading, and a
// source with the v2 sample topic twice, as Roman history and as Napoleon, so
// a leader's chapters (backend/data/leaders/napoleon.json) have lessons to
// point to.
import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:maximus/app/router.dart';
import 'package:maximus/core/widgets/widgets.dart';
import 'package:maximus/data/db/app_database.dart';
import 'package:maximus/data/records/record_store.dart';
import 'package:maximus/data/repositories/story_repository.dart';
import 'package:maximus/features/streak/streak.dart' show nowProvider;

import '../../app_harness.dart';
import '../../fakes/fake_story_source.dart';
import '../../fakes/v2_content.dart';
import '../../fakes/v2_quiz_content.dart';
import '../../helpers.dart';

const roman = 'roman-history';

class WeekSource extends V2QuizDevSource {
  /// Title requests fail while true.
  bool offline = false;

  @override
  Future<String> catalogueJson() async {
    final j = jsonDecode(await super.catalogueJson()) as Map<String, dynamic>;
    final titles = (j['titles'] as List).cast<Map<String, dynamic>>();
    final roman = titles.firstWhere((t) => t['id'] == 'roman-history');
    j['titles'] = [
      ...titles,
      {...roman, 'id': 'napoleon', 'name': 'Napoleon'},
    ];
    return jsonEncode(j);
  }

  @override
  Future<String> titleJson(String id) async {
    if (offline) throw StateError('offline');
    if (id != 'napoleon') return super.titleJson(id);
    final roman = jsonEncode(v2RomanHistory()..['quiz'] = v2Quiz());
    return jsonEncode({
      ...jsonDecode(roman.replaceAll('roman-history', 'napoleon'))
          as Map<String, dynamic>,
      'name': 'Napoleon',
    });
  }
}

class World {
  World(this.h, this.db, this.source);

  final AppHarness h;
  final AppDatabase db;
  final WeekSource source;
}

/// The app at [now]; [before] fills the database with the clock it sets.
Future<World> pumpWeek(
  WidgetTester tester, {
  required DateTime now,
  Future<void> Function(AppDatabase db, void Function(DateTime) at)? before,
  bool offline = false,
}) async {
  usePixel8(tester);
  var clock = now;
  final db = AppDatabase(NativeDatabase.memory(), clock: () => clock);
  if (before != null) {
    await AppHarness.run(tester, () => before(db, (t) => clock = t));
  }
  clock = now;
  final source = WeekSource()..offline = offline;
  final h = await AppHarness.pump(
    tester,
    db: db,
    contentSource: source,
    overrides: [
      nowProvider.overrideWithValue(now),
      storySourceProvider.overrideWithValue(FakeStorySource()),
    ],
  );
  return World(h, db, source);
}

Future<void> readLessons(AppDatabase db, String title, List<int> lessons) async {
  for (final i in lessons) {
    await db.userStateDao.completeLesson(
      titleId: title,
      lessonId: '$title.l0$i',
      lessonIndex: i,
    );
  }
}

Future<void> missQuestion(AppDatabase db, String id) => db
    .into(db.quizResults)
    .insert(
      QuizResultsCompanion.insert(
        titleId: id.split('.').first,
        score: 0,
        total: 1,
        questionIds: jsonEncode([id]),
        wrongIds: jsonEncode([id]),
        contentVersion: 1,
        takenAt: db.clock(),
      ),
    );

/// Read once: a stream's first value never arrives in fake time.
Future<List<StoredRecord>> records(
  WidgetTester tester,
  AppDatabase db,
  RecordKind kind,
) async {
  final all = await AppHarness.run(tester, db.settingsDao.readAll);
  final prefix = 'rec:${kind.value}:';
  return [
    for (final MapEntry(:key, :value) in all.entries)
      if (key.startsWith(prefix))
        StoredRecord(
          key.substring(prefix.length),
          (jsonDecode(value) as Map)['data'] as Map<String, dynamic>,
          DateTime.fromMillisecondsSinceEpoch(
            (jsonDecode(value) as Map)['at'] as int,
            isUtc: true,
          ),
        ),
  ];
}

Future<void> openPage(WidgetTester tester, AppRoute route) async {
  GoRouter.of(tester.element(find.byType(Scaffold).first)).push(route.path);
  await AppHarness.settle(tester);
}

Future<void> tapOn(WidgetTester tester, Finder f) async {
  // Mid screen: Home's bar floats over the top.
  await Scrollable.maybeOf(
    tester.element(f),
  )?.position.ensureVisible(tester.renderObject(f), alignment: 0.5);
  await tester.pump();
  await tester.tap(f);
  await AppHarness.settle(tester);
}

/// The right option of every sample question starts with "Right".
Future<void> answer(WidgetTester tester, {required bool right}) => tapOn(
  tester,
  find
      .byWidgetPredicate(
        (w) => w is AnswerOption && w.label.startsWith('Right') == right,
      )
      .first,
);

final sunday = DateTime(2026, 12, 27, 10);
DateTime dec(int day) => DateTime(2026, 12, day, 18);

/// Wednesday: two lessons and two of Napoleon's chapters.
Future<void> goodWeek(AppDatabase db, void Function(DateTime) at) async {
  at(dec(23));
  await readLessons(db, roman, [1, 2]);
  final store = SettingsRecordStore(db);
  await store.put(RecordKind.chapter, 'napoleon.who');
  await store.put(RecordKind.chapter, 'napoleon.rise');
}
