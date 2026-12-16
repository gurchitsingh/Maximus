// The journey path of a title (FLOW 4 "Journey map", LESSON_FORMAT 4.1):
// Lesson 1, Lesson 2, Quiz 1, Lesson 3, Lesson 4, Quiz 2 ... Final test.
// Pure: built from the lessons, the read lessons and the finished quizzes.
// Nothing is ever locked; the states only say what is done and what is next.
import '../../data/db/app_database.dart' show QuizResultRow;
import '../../data/models/title.dart';
import '../quiz/title_quizzes.dart';

export '../quiz/title_quizzes.dart' show finalQuizKey, miniQuizKey;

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
    this.result,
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

  /// Best result of a finished quiz: "4 of 5", or "Strong, 9 of 12" for a
  /// final test.
  final String? result;

  bool get isDone => state == JourneyState.done;

  /// TalkBack label: "Lesson 3: Rome against Carthage, done".
  String get semanticsLabel {
    final s = switch (state) {
      JourneyState.done => 'done',
      JourneyState.current => 'up next',
      JourneyState.notYet => 'not done yet',
    };
    return result == null
        ? '$label: $description, $s'
        : '$label: $description, $s, best $result';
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

/// Builds the path. [readLessonIds] are completed lessons; [doneQuizzes]
/// holds [miniQuizKey]s and [finalQuizKey] of finished quizzes, and
/// [results] their best result lines. Without [miniQuizzes] (a v1 title,
/// whose one bank has no pairs) the path is the lessons, then the quiz.
///
/// The current node is the first unfinished node after the last finished
/// one (wrapping to the first unfinished node), so a skipped quiz never
/// traps Continue: reading on moves it forward.
Journey buildJourney({
  required List<Lesson> lessons,
  required Set<String> readLessonIds,
  Set<String> doneQuizzes = const {},
  Map<String, String> results = const {},
  bool miniQuizzes = true,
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
    if (miniQuizzes && endOfPair) {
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
      miniQuizzes ? 'Final test' : 'Quiz',
      miniQuizzes ? 'Questions from every lesson' : 'Questions on every lesson',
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
        result: raw[i].$6 ? results[raw[i].$5] : null,
        state: raw[i].$6
            ? JourneyState.done
            : (i == current ? JourneyState.current : JourneyState.notYet),
      ),
  ]);
}

/// Which quizzes of [detail] are finished, from the stored attempts
/// (TitleQuizzes.quizKeyOf). In a v1 title any attempt counts as its one
/// quiz, keyed [finalQuizKey].
Set<String> doneQuizzes(TitleDetail detail, Iterable<QuizResultRow> results) =>
    detail.bestAttempts(results).keys.toSet();
