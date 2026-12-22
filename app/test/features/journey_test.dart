// Journey path (FLOW 4, LESSON_FORMAT 4.1): order, states, Continue.
import 'dart:async';
import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show Navigator;
import 'package:maximus/core/widgets/widgets.dart';
import 'package:maximus/data/api/api_error.dart';
import 'package:maximus/data/db/app_database.dart';
import 'package:maximus/data/models/title.dart';
import 'package:maximus/data/providers.dart';
import 'package:maximus/data/repositories/content_repository.dart';
import 'package:maximus/features/journey/journey.dart';
import 'package:maximus/features/journey/journey_screen.dart';

import '../app_harness.dart';
import '../fakes/v2_content.dart';
import '../helpers.dart';

const _roman = 'roman-history';

Lesson lesson(int i) => Lesson(
  id: 't.l0$i',
  titleId: 't',
  index: i,
  heading: 'Heading $i',
  body: 'b',
  readingMinutes: 1,
);

QuizResultRow result(String titleId, List<String> ids) => QuizResultRow(
  id: 1,
  syncId: 'x',
  dirty: false,
  deleted: false,
  updatedAt: DateTime.utc(2026),
  titleId: titleId,
  score: 1,
  total: ids.length,
  questionIds: jsonEncode(ids),
  wrongIds: '[]',
  contentVersion: 1,
  takenAt: DateTime.utc(2026),
);

/// Title fetches fail with [error] while it is set, wait on [gate] if any.
class FlakySource extends SyncDevSource {
  Object? error;
  Completer<void>? gate;
  String? body;
  int titleCalls = 0;

  @override
  Future<String> titleJson(String id) async {
    titleCalls++;
    await gate?.future;
    if (error case final e?) throw e;
    return body ?? await super.titleJson(id);
  }
}

void main() {
  group('loading', () {
    const offline = ApiException(code: ApiException.offline);
    const broken = ApiException(code: 'internal_error', status: 500);

    for (final (error, title) in [
      (offline, 'Not available offline'),
      (broken, 'Could not open this topic'),
    ]) {
      testWidgets('a failed fetch shows "$title", retry loads', (tester) async {
        usePixel8(tester);
        final source = FlakySource()..error = error;
        await AppHarness.pump(tester, contentSource: source);
        unawaited(
          openJourney(tester.element(find.byType(Navigator).last), _roman),
        );
        await AppHarness.settle(tester);
        expect(find.text(title), findsOneWidget);
        expect(source.titleCalls, 1, reason: 'no hidden automatic retries');

        // Retry shows that it is working, then the journey.
        source
          ..error = null
          ..gate = Completer<void>();
        await tester.tap(find.text('Try again'));
        await AppHarness.settle(tester);
        expect(find.byType(TextSkeleton), findsOneWidget);
        source.gate!.complete();
        await AppHarness.settle(tester);
        expect(find.byType(JourneyNodeTile), findsWidgets);
      });
    }

    test('a fetch slower than the wait replaces the old copy', () async {
      final db = AppDatabase(NativeDatabase.memory());
      final source = FlakySource();
      final c = ProviderContainer(
        overrides: [
          databaseProvider.overrideWithValue(db),
          contentSourceProvider.overrideWithValue(source),
          contentRepositoryProvider.overrideWithValue(
            ContentRepository(db, source, cachedWait: Duration.zero),
          ),
        ],
      );
      addTearDown(() async {
        c.dispose();
        await db.close();
      });
      final old = jsonDecode(await source.titleJson(_roman))
        ..['content_version'] = 77
        ..['name'] = 'Old';
      await db.contentCacheDao.putTitle(
        titleId: _roman,
        payload: jsonEncode(old),
        contentVersion: 77,
      );
      source.gate = Completer<void>();
      final sub = c.listen(titleDetailProvider(_roman), (_, _) {});
      final first = await c.read(titleDetailProvider(_roman).future);
      expect(first.summary.name, 'Old');
      source.gate!.complete();
      for (var i = 0; i < 100 && sub.read().value?.summary.name == 'Old'; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      expect(sub.read().value!.summary.name, isNot('Old'));
    });

    test(
      'an old copy shown offline is checked again on the next open',
      () async {
        final db = AppDatabase(NativeDatabase.memory());
        final source = FlakySource();
        final c = ProviderContainer(
          overrides: [
            databaseProvider.overrideWithValue(db),
            contentSourceProvider.overrideWithValue(source),
          ],
        );
        addTearDown(() async {
          c.dispose();
          await db.close();
        });
        final old = jsonDecode(await source.titleJson(_roman))
          ..['content_version'] = 77
          ..['name'] = 'Old';
        await db.contentCacheDao.putTitle(
          titleId: _roman,
          payload: jsonEncode(old),
          contentVersion: 77,
        );
        source.error = offline;
        Future<String> open() async {
          final sub = c.listen(titleDetailProvider(_roman), (_, _) {});
          final d = await c.read(titleDetailProvider(_roman).future);
          sub.close();
          await Future<void>.delayed(Duration.zero);
          return d.summary.name;
        }

        expect(await open(), 'Old');
        source.error = null;
        expect(await open(), isNot('Old'));
        final calls = source.titleCalls;
        await open();
        expect(source.titleCalls, calls, reason: 'current: no more fetches');
      },
    );
  });

  final five = [for (var i = 1; i <= 5; i++) lesson(i)];

  test('order: lessons in pairs, a quiz after each pair, final test last', () {
    final j = buildJourney(lessons: five, readLessonIds: {});
    expect(j.nodes.map((n) => n.label), [
      'Lesson 1',
      'Lesson 2',
      'Quiz 1',
      'Lesson 3',
      'Lesson 4',
      'Quiz 2',
      'Lesson 5',
      'Quiz 3',
      'Final test',
    ]);
    expect(j.nodes[2].description, 'Quick check on lessons 1 and 2');
    // An odd last lesson is a pair alone (LESSON_FORMAT 4.1).
    expect(j.nodes[7].description, 'Quick check on lesson 5');
    expect(j.nodes.first.description, 'Heading 1');
    expect(j.nodes.last.quiz, finalQuizKey);
  });

  test('nothing read: lesson 1 is current, the rest not yet, none locked', () {
    final j = buildJourney(lessons: five, readLessonIds: {});
    expect(j.next!.label, 'Lesson 1');
    expect(
      j.nodes.skip(1).every((n) => n.state == JourneyState.notYet),
      isTrue,
    );
    expect(j.nodes.first.semanticsLabel, 'Lesson 1: Heading 1, up next');
  });

  test('after lessons 1 and 2, Continue goes to Quiz 1', () {
    final j = buildJourney(lessons: five, readLessonIds: {'t.l01', 't.l02'});
    expect(j.next!.label, 'Quiz 1');
    expect(j.nodes[0].isDone && j.nodes[1].isDone, isTrue);
    expect(j.lessonsDone, 2);
  });

  test('a skipped quiz never traps Continue', () {
    final j = buildJourney(
      lessons: five,
      readLessonIds: {'t.l01', 't.l02', 't.l03'},
    );
    expect(j.next!.label, 'Lesson 4');
    expect(j.nodes[2].state, JourneyState.notYet);
  });

  test('read out of order: next unfinished after the last done node', () {
    final j = buildJourney(lessons: five, readLessonIds: {'t.l05'});
    expect(j.next!.label, 'Quiz 3');
  });

  test('wraps to the first unfinished node; all done has no next', () {
    final all = {for (final l in five) l.id};
    final quizzes = {'1', '2', '3', finalQuizKey};
    var j = buildJourney(
      lessons: five,
      readLessonIds: all.difference({'t.l01'}),
      doneQuizzes: quizzes,
    );
    expect(j.next!.label, 'Lesson 1');
    j = buildJourney(lessons: five, readLessonIds: all, doneQuizzes: quizzes);
    expect(j.next, isNull);
  });

  test('doneQuizzes: v2 mini by pair, final by set; v1 any attempt', () {
    final v2 = v2RomanHistory();
    v2['quiz'] = [
      for (final (id, set, lesson) in [
        ('m1', 'mini', 'roman-history.l01'),
        ('m2', 'mini', 'roman-history.l02'),
        ('m3', 'mini', 'roman-history.l03'),
        ('f1', 'final', 'roman-history.l05'),
      ])
        {
          'id': id,
          'title_id': 'roman-history',
          'lesson_id': lesson,
          'prompt': 'p',
          'options': ['a', 'b'],
          'correct_index': 0,
          'explanation': 'e',
          'difficulty': 'easy',
          'status': 'draft',
          'quiz_set': set,
          'page': 1,
          'quote': 'q',
        },
    ];
    final d = TitleDetail.fromJson(v2);
    expect(
      doneQuizzes(d, [
        result('roman-history', ['m1', 'm2']),
        result('roman-history', ['f1']),
        // Mixed pairs or another title count for nothing.
        result('roman-history', ['m2', 'm3']),
        result('chanakya', ['m3']),
      ]),
      {'1', finalQuizKey},
    );

    v2['lesson_format'] = 1;
    expect(
      doneQuizzes(TitleDetail.fromJson(v2), [
        result('roman-history', ['x']),
      ]),
      {finalQuizKey},
    );
  });
}
