// The quizzes of one title (LESSON_FORMAT 4): which questions make up each
// mini quiz and the final test, which quiz a stored attempt was, and the
// best attempt per quiz. A v1 title has one quiz: 6 random questions.
import 'dart:convert';

import '../../data/db/app_database.dart' show QuizResultRow;
import '../../data/models/title.dart';
import '../../domain/quiz/quiz_sets.dart';

/// Key of the mini quiz after lesson pair [pair] (1-based). Also the route
/// segment of `AppRoute.journeyQuiz`.
String miniQuizKey(int pair) => '$pair';

const finalQuizKey = 'final';

/// The pair number of a mini quiz key, null for anything else.
int? pairOfKey(String key) {
  final n = int.tryParse(key);
  return n != null && n > 0 ? n : null;
}

/// "Quiz 2", "Final test".
String quizName(String key) =>
    key == finalQuizKey ? 'Final test' : 'Quiz ${pairOfKey(key) ?? key}';

extension TitleQuizzes on TitleDetail {
  /// Mini quizzes and a final test (v2). False: one random quiz (v1).
  bool get hasQuizSets => lessonFormat >= 2;

  /// Lesson id → its pair.
  Map<String, int> get lessonPairs => {
    for (var i = 0; i < lessons.length; i++) lessons[i].id: pairOfPosition(i),
  };

  int get pairCount => lessons.isEmpty ? 0 : pairOfPosition(lessons.length - 1);

  /// The pair's mini bank: `mini` questions of its lessons only.
  List<QuizQuestion> miniBank(int pair) {
    final pairs = lessonPairs;
    return [
      for (final q in quiz)
        if (q.quizSet == 'mini' && pairs[q.lessonId] == pair) q,
    ];
  }

  List<QuizQuestion> get finalBank => [
    for (final q in quiz)
      if (q.quizSet == 'final') q,
  ];

  /// The final bank as the picker sees it, in lesson order.
  List<SetQuestion> get finalSetQuestions {
    final position = {
      for (var i = 0; i < lessons.length; i++) lessons[i].id: i,
    };
    final bank = finalBank;
    return [
      for (var i = 0; i < bank.length; i++)
        SetQuestion(
          id: bank[i].id,
          pair: position[bank[i].lessonId] == null
              ? null
              : pairOfPosition(position[bank[i].lessonId]!),
          order:
              ((position[bank[i].lessonId] ?? lessons.length) * 3 +
                      (bank[i].page ?? 0)) *
                  1000 +
              i,
        ),
    ];
  }

  /// Which quiz an attempt of these question ids was: a mini quiz key when
  /// all are `mini` questions of one pair, [finalQuizKey] when all are
  /// `final`, null otherwise (or ids no longer in the bank). In a v1 title
  /// every attempt is its one quiz, keyed [finalQuizKey].
  String? quizKeyOf(List<String> questionIds) {
    if (!hasQuizSets) return finalQuizKey;
    final byId = {for (final q in quiz) q.id: q};
    final qs = [for (final id in questionIds) ?byId[id]];
    if (qs.isEmpty) return null;
    if (qs.every((q) => q.quizSet == 'final')) return finalQuizKey;
    if (qs.every((q) => q.quizSet == 'mini')) {
      final pairs = lessonPairs;
      final of = {for (final q in qs) pairs[q.lessonId]};
      if (of.length == 1 && of.single != null) return miniQuizKey(of.single!);
    }
    return null;
  }

  /// Best attempt per quiz key (ties: the latest).
  Map<String, QuizResultRow> bestAttempts(Iterable<QuizResultRow> results) {
    final out = <String, QuizResultRow>{};
    for (final r in results) {
      if (r.titleId != id) continue;
      final List<String> ids;
      try {
        ids = (jsonDecode(r.questionIds) as List<Object?>)
            .whereType<String>()
            .toList();
      } on FormatException {
        continue;
      }
      final key = quizKeyOf(ids);
      if (key == null) continue;
      final best = out[key];
      if (best == null ||
          _ratio(r) > _ratio(best) ||
          (_ratio(r) == _ratio(best) && r.id > best.id)) {
        out[key] = r;
      }
    }
    return out;
  }

  /// Lessons of the missed questions, in lesson order, each once.
  List<Lesson> lessonsToReread(Iterable<String> missedIds) {
    final byId = {for (final q in quiz) q.id: q};
    final ids = {for (final m in missedIds) byId[m]?.lessonId};
    return [
      for (final l in lessons)
        if (ids.contains(l.id)) l,
    ];
  }
}

/// The best-result line of a quiz on the journey map: "4 of 5", or
/// "Strong, 9 of 12" for the final test of a v2 title.
String bestLine(String key, QuizResultRow r, {required bool sets}) {
  final score = '${r.score} of ${r.total}';
  return sets && key == finalQuizKey
      ? '${ratingBand(r.score, r.total).label}, $score'
      : score;
}

double _ratio(QuizResultRow r) => r.total == 0 ? 0 : r.score / r.total;
