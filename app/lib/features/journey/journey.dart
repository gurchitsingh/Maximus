// The journey path of a title (FLOW 4 "Journey map", LESSON_FORMAT 4.1):
// Lesson 1, Lesson 2, Quiz 1, Lesson 3, Lesson 4, Quiz 2 ... Final test.
// Pure: built from the lessons, the read lessons and the finished quizzes.
// Nothing is ever locked; the states only say what is done and what is next.
import 'dart:convert';

import '../../data/db/app_database.dart' show QuizResultRow;
import '../../data/models/title.dart';

enum JourneyKind { lesson, quiz, finalTest }

enum JourneyState { done, current, notYet }

class JourneyNode {
  const JourneyNode({
    required this.kind,
    required this.label,
    required this.description,
    required this.state,
    this.lesson,
    this.quiz,
  });

  final JourneyKind kind;

  /// "Lesson 3", "Quiz 2", "Final test".
  final String label;

  /// One line under the label.
  final String description;
  final JourneyState state;

  /// The lesson, for a lesson node.
  final Lesson? lesson;

  /// The quiz route key: the pair number ("1", "2") or "final".
  final String? quiz;

  bool get isDone => state == JourneyState.done;

  /// TalkBack label: "Lesson 3: Rome against Carthage, done".
  String get semanticsLabel {
    final s = switch (state) {
      JourneyState.done => 'done',
      JourneyState.current => 'up next',
      JourneyState.notYet => 'not done yet',
    };
    return '$label: $description, $s';
  }
}

class Journey {
  const Journey(this.nodes);

  final List<JourneyNode> nodes;

  /// The node Continue opens, null when every node is done.
  JourneyNode? get next {
    for (final n in nodes) {
      if (n.state == JourneyState.current) return n;
    }
    return null;
  }

  int get lessonsDone =>
      nodes.where((n) => n.kind == JourneyKind.lesson && n.isDone).length;

  int get lessonCount =>
      nodes.where((n) => n.kind == JourneyKind.lesson).length;
}

/// Key of the mini quiz after lesson pair [pair] (1-based).
String miniQuizKey(int pair) => '$pair';

const finalQuizKey = 'final';

/// Builds the path. [readLessonIds] are completed lessons; [doneQuizzes]
/// holds [miniQuizKey]s and [finalQuizKey] of finished quizzes.
///
/// The current node is the first unfinished node after the last finished
/// one (wrapping to the first unfinished node), so a skipped quiz never
/// traps Continue: reading on moves it forward.
Journey buildJourney({
  required List<Lesson> lessons,
  required Set<String> readLessonIds,
  Set<String> doneQuizzes = const {},
}) {
  final raw = <(JourneyKind, String, String, Lesson?, String?, bool)>[];
  for (var i = 0; i < lessons.length; i++) {
    final l = lessons[i];
    raw.add((
      JourneyKind.lesson,
      'Lesson ${l.index}',
      l.heading,
      l,
      null,
      readLessonIds.contains(l.id),
    ));
    final endOfPair = i.isOdd || i == lessons.length - 1;
    if (endOfPair) {
      final pair = i ~/ 2 + 1;
      final first = lessons[i - (i.isOdd ? 1 : 0)].index;
      final last = l.index;
      raw.add((
        JourneyKind.quiz,
        'Quiz $pair',
        first == last
            ? 'Quick check on lesson $first'
            : 'Quick check on lessons $first and $last',
        null,
        miniQuizKey(pair),
        doneQuizzes.contains(miniQuizKey(pair)),
      ));
    }
  }
  if (lessons.isNotEmpty) {
    raw.add((
      JourneyKind.finalTest,
      'Final test',
      'Questions from every lesson',
      null,
      finalQuizKey,
      doneQuizzes.contains(finalQuizKey),
    ));
  }

  final lastDone = raw.lastIndexWhere((r) => r.$6);
  var current = -1;
  for (var i = lastDone + 1; i < raw.length; i++) {
    if (!raw[i].$6) {
      current = i;
      break;
    }
  }
  if (current < 0) current = raw.indexWhere((r) => !r.$6);

  return Journey([
    for (var i = 0; i < raw.length; i++)
      JourneyNode(
        kind: raw[i].$1,
        label: raw[i].$2,
        description: raw[i].$3,
        lesson: raw[i].$4,
        quiz: raw[i].$5,
        state: raw[i].$6
            ? JourneyState.done
            : (i == current ? JourneyState.current : JourneyState.notYet),
      ),
  ]);
}

/// Which quizzes of [detail] are finished, from the stored attempts. A v2
/// attempt is a mini quiz when its questions are `mini` questions of one
/// lesson pair, and the final test when they are `final` questions. In a v1
/// title any attempt counts as the final test (its only quiz).
Set<String> doneQuizzes(TitleDetail detail, Iterable<QuizResultRow> results) {
  final byId = {for (final q in detail.quiz) q.id: q};
  final pairOf = <String, int>{
    for (var i = 0; i < detail.lessons.length; i++)
      detail.lessons[i].id: i ~/ 2 + 1,
  };
  final out = <String>{};
  for (final r in results) {
    if (r.titleId != detail.id) continue;
    if (detail.lessonFormat < 2) {
      out.add(finalQuizKey);
      continue;
    }
    final List<Object?> ids;
    try {
      ids = jsonDecode(r.questionIds) as List<Object?>;
    } on FormatException {
      continue;
    }
    final qs = [for (final id in ids) ?byId[id]];
    if (qs.isEmpty) continue;
    if (qs.every((q) => q.quizSet == 'final')) {
      out.add(finalQuizKey);
    } else if (qs.every((q) => q.quizSet == 'mini')) {
      final pairs = {for (final q in qs) pairOf[q.lessonId]};
      if (pairs.length == 1 && pairs.single != null) {
        out.add(miniQuizKey(pairs.single!));
      }
    }
  }
  return out;
}
