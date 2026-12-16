// Quiz sets of a v2 title (LESSON_FORMAT 4): mini pick, final pick, rating
// bands, which quiz an attempt was, best attempts and the v1 journey.
import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:maximus/data/db/app_database.dart';
import 'package:maximus/data/models/title.dart';
import 'package:maximus/domain/quiz/quiz_sets.dart';
import 'package:maximus/features/journey/journey.dart';
import 'package:maximus/features/quiz/title_quizzes.dart';

import '../fakes/v2_content.dart';
import '../fakes/v2_quiz_content.dart';

QuizResultRow row(int id, List<String> ids, int score) => QuizResultRow(
  id: id,
  syncId: 's$id',
  dirty: true,
  deleted: false,
  updatedAt: DateTime.utc(2026),
  titleId: 'roman-history',
  score: score,
  total: ids.length,
  questionIds: jsonEncode(ids),
  wrongIds: '[]',
  contentVersion: 1,
  takenAt: DateTime.utc(2026),
);

TitleDetail detail() =>
    TitleDetail.fromJson(v2RomanHistory()..['quiz'] = v2Quiz());

void main() {
  group('rating bands (LESSON_FORMAT 4.4)', () {
    test('boundaries 49, 50, 69, 70, 89, 90', () {
      expect(ratingBand(49, 100), RatingBand.justStarting);
      expect(ratingBand(50, 100), RatingBand.gettingThere);
      expect(ratingBand(69, 100), RatingBand.gettingThere);
      expect(ratingBand(70, 100), RatingBand.strong);
      expect(ratingBand(89, 100), RatingBand.strong);
      expect(ratingBand(90, 100), RatingBand.master);
      expect(ratingBand(12, 12), RatingBand.master);
    });

    test('the percent is rounded down', () {
      // 8 of 12 = 66.7 %, 11 of 12 = 91.7 %, 6 of 12 = 50 %.
      expect(scorePercent(8, 12), 66);
      expect(ratingBand(11, 12), RatingBand.master);
      expect(ratingBand(6, 12), RatingBand.gettingThere);
      expect(ratingBand(5, 12), RatingBand.justStarting);
      expect(scorePercent(0, 0), 0);
    });

    test('band names and lines are the fixed copy', () {
      expect(RatingBand.master.label, 'Master');
      expect(
        RatingBand.gettingThere.line,
        'Reread the lessons you missed, then try again.',
      );
    });
  });

  group('mini pick', () {
    final bank = [for (var i = 0; i < 8; i++) 'q$i'];

    test('5 of a larger bank, no repeats, unseen first', () {
      for (var seed = 0; seed < 20; seed++) {
        final pick = pickMini(
          bank: bank,
          seen: {'q0', 'q1', 'q2', 'q3', 'q4'},
          random: Random(seed),
        );
        expect(pick.ids, hasLength(5));
        expect(pick.ids.toSet(), hasLength(5));
        expect(pick.ids.take(3).toSet(), {'q5', 'q6', 'q7'});
        expect(pick.newCycle, isTrue);
      }
    });

    test('a bank of 4 gives all 4', () {
      final pick = pickMini(
        bank: bank.take(4).toList(),
        seen: const {},
        random: Random(1),
      );
      expect(pick.ids.toSet(), {'q0', 'q1', 'q2', 'q3'});
      expect(pick.newCycle, isFalse);
    });
  });

  group('final pick', () {
    test('a bank of 12 is shown whole, in lesson order', () {
      final d = detail();
      final ids = pickFinal(bank: d.finalSetQuestions, random: Random(3));
      expect(ids, [
        for (var l = 1; l <= 6; l++)
          for (final p in [1, 2]) 'roman-history.f$l$p',
      ]);
    });

    test('a bank over 12 gives 12 with at least one per pair', () {
      final bank = [
        for (var i = 0; i < 20; i++)
          // Pair 3 has a single question.
          SetQuestion(id: 'q$i', pair: i == 19 ? 3 : 1 + i % 2, order: i),
      ];
      for (var seed = 0; seed < 30; seed++) {
        final ids = pickFinal(bank: bank, random: Random(seed));
        expect(ids, hasLength(finalTestMax));
        expect(ids.toSet(), hasLength(finalTestMax));
        final pairs = {
          for (final id in ids) bank.firstWhere((q) => q.id == id).pair,
        };
        expect(pairs, {1, 2, 3});
        final orders = [for (final id in ids) int.parse(id.substring(1))];
        expect(orders, [...orders]..sort());
      }
    });
  });

  group('title quizzes', () {
    test('banks: mini by pair, final, pair count', () {
      final d = detail();
      expect(d.hasQuizSets, isTrue);
      expect(d.pairCount, 3);
      expect(d.miniBank(1), hasLength(6));
      expect(d.miniBank(2), hasLength(4));
      expect(d.miniBank(3), isEmpty);
      expect(d.finalBank, hasLength(12));
      expect(pairOfKey('2'), 2);
      expect(pairOfKey(finalQuizKey), isNull);
      expect(quizName('2'), 'Quiz 2');
      expect(quizName(finalQuizKey), 'Final test');
    });

    test('best attempt per quiz, and the journey shows it', () {
      final d = detail();
      final mini = [for (var i = 1; i <= 5; i++) 'roman-history.m1$i'];
      final fin = [for (final q in d.finalBank) q.id];
      final best = d.bestAttempts([
        row(1, mini, 2),
        row(2, mini, 4),
        row(3, mini, 3),
        row(4, fin, 9),
        row(5, fin, 9), // a tie: the latest wins
      ]);
      expect(best.keys.toSet(), {'1', finalQuizKey});
      expect(best['1']!.score, 4);
      expect(best[finalQuizKey]!.id, 5);
      expect(
        bestLine(finalQuizKey, best[finalQuizKey]!, sets: true),
        'Strong, 9 of 12',
      );
      expect(bestLine('1', best['1']!, sets: true), '4 of 5');

      final j = buildJourney(
        lessons: d.lessons,
        readLessonIds: const {},
        doneQuizzes: best.keys.toSet(),
        results: {
          for (final e in best.entries)
            e.key: bestLine(e.key, e.value, sets: true),
        },
      );
      final quiz1 = j.nodes.firstWhere((n) => n.label == 'Quiz 1');
      expect(quiz1.isDone, isTrue);
      expect(quiz1.result, '4 of 5');
      expect(quiz1.semanticsLabel, endsWith('done, best 4 of 5'));
      expect(j.nodes.firstWhere((n) => n.label == 'Quiz 2').result, isNull);
    });

    test('lessons to read again: lesson order, each once', () {
      final d = detail();
      expect(
        d
            .lessonsToReread([
              'roman-history.f61',
              'roman-history.f21',
              'roman-history.f22',
              'gone',
            ])
            .map((l) => l.index),
        [2, 6],
      );
    });

    test('a v1 title: lessons then one Quiz, no mini quizzes', () {
      final v1 = TitleDetail.fromJson(v2RomanHistory()..['lesson_format'] = 1);
      expect(v1.hasQuizSets, isFalse);
      final j = buildJourney(
        lessons: v1.lessons,
        readLessonIds: const {},
        miniQuizzes: false,
      );
      expect(j.nodes.map((n) => n.label), [
        for (final l in v1.lessons) 'Lesson ${l.index}',
        'Quiz',
      ]);
      expect(j.nodes.last.quiz, finalQuizKey);
    });
  });
}
