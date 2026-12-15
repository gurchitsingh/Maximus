// Journey path (FLOW 4, LESSON_FORMAT 4.1): order, states, Continue.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:maximus/data/db/app_database.dart';
import 'package:maximus/data/models/title.dart';
import 'package:maximus/features/journey/journey.dart';

import '../fakes/v2_content.dart';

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

void main() {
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
