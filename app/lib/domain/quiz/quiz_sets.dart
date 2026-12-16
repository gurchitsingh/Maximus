// Quiz sets of a v2 title (docs/LESSON_FORMAT.md 4): a mini quiz per lesson
// pair and one final test, with the rating bands of the final test. Pure
// Dart: the Random is injected so tests can seed it.
import 'dart:math';

import 'package:meta/meta.dart';

import 'quiz_picker.dart';

/// Questions in a mini quiz: 5, or all of a bank of 4.
const miniQuizLength = 5;

/// Most questions in a final test.
const finalTestMax = 12;

/// Pair of the lesson at [position] (0-based, in lesson order): lessons 1
/// and 2 are pair 1. An odd last lesson is a pair alone.
int pairOfPosition(int position) => position ~/ 2 + 1;

/// What the picker needs to know about one question.
@immutable
class SetQuestion {
  const SetQuestion({
    required this.id,
    required this.pair,
    required this.order,
  });

  final String id;

  /// Lesson pair of the question's lesson; null when it names no lesson.
  final int? pair;

  /// Sort key for lesson order (lesson position, then page, then bank order).
  final int order;
}

/// A mini quiz: up to [miniQuizLength] of the pair's bank, unseen first, no
/// repeats (CONTRACTS 7.1 with 5 in place of 6).
QuizPick pickMini({
  required List<String> bank,
  required Set<String> seen,
  required Random random,
}) => pickQuiz(
  bank: bank,
  seen: seen,
  random: random,
  count: min(miniQuizLength, bank.length),
);

/// The final test: the whole bank when it has at most [finalTestMax]
/// questions. A larger bank gives one random question per pair first, then
/// random others up to [finalTestMax]. Shown in lesson order.
List<String> pickFinal({
  required List<SetQuestion> bank,
  required Random random,
}) {
  final byId = {for (final q in bank) q.id: q};
  final List<SetQuestion> chosen;
  if (byId.length <= finalTestMax) {
    chosen = byId.values.toList();
  } else {
    final shuffled = byId.values.toList()..shuffle(random);
    final picked = <SetQuestion>[];
    final pairs = <int>{};
    for (final q in shuffled) {
      if (q.pair != null && pairs.add(q.pair!)) picked.add(q);
    }
    for (final q in shuffled) {
      if (picked.length >= finalTestMax) break;
      if (!picked.contains(q)) picked.add(q);
    }
    chosen = picked.take(finalTestMax).toList();
  }
  chosen.sort((a, b) => a.order.compareTo(b.order));
  return [for (final q in chosen) q.id];
}

/// Rating band of the final test (LESSON_FORMAT 4.4).
enum RatingBand {
  master('Master', 'You know this story inside out.'),
  strong('Strong', 'A few details to look at again.'),
  gettingThere(
    'Getting there',
    'Reread the lessons you missed, then try again.',
  ),
  justStarting(
    'Just starting',
    'Go through the lessons once more, then retry.',
  );

  const RatingBand(this.label, this.line);

  final String label;
  final String line;
}

/// Correct first answers ÷ questions shown, as a percent, rounded down.
int scorePercent(int score, int total) =>
    total <= 0 ? 0 : (score * 100) ~/ total;

RatingBand ratingBand(int score, int total) =>
    switch (scorePercent(score, total)) {
      >= 90 => RatingBand.master,
      >= 70 => RatingBand.strong,
      >= 50 => RatingBand.gettingThere,
      _ => RatingBand.justStarting,
    };
