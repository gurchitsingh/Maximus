// The weekly test (docs/LEADERS_CONTRACT.md 5): what was read in the open
// week, its questions, the test being taken, and the finished one.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:meta/meta.dart';

import '../../data/models/leader.dart';
import '../../data/models/title.dart';
import '../../data/providers.dart';
import '../../data/records/record_store.dart';
import '../../data/repositories/story_repository.dart';
import '../../domain/quiz/quiz_scoring.dart';
import '../../domain/weekly/days.dart';
import '../../domain/weekly/weekly_test.dart';
import '../auth/auth_controller.dart' show currentUserProvider;
import '../streak/streak.dart' show nowProvider;
import 'question_lookup.dart';

Duration? _noRetry(int count, Object error) => null;

/// One topic or leader of the week, as the start page lists it.
@immutable
class WeekPart {
  const WeekPart({
    required this.id,
    required this.name,
    required this.lessonIds,
    this.title,
    this.leaderId,
    this.lessons = 0,
    this.chapters = 0,
  });

  /// Topic id or leader id; the `parts` id of the stored result.
  final String id;
  final String name;
  final Set<String> lessonIds;

  /// The topic, for its cover.
  final TitleSummary? title;

  /// Set when chapters of this leader were done.
  final String? leaderId;
  final int lessons;
  final int chapters;

  /// "3 lessons", "2 chapters", or both.
  String get amount => [
    if (lessons > 0) '$lessons ${lessons == 1 ? 'lesson' : 'lessons'}',
    if (chapters > 0) '$chapters ${chapters == 1 ? 'chapter' : 'chapters'}',
  ].join(', ');
}

@immutable
class WeeklyTest {
  const WeeklyTest({
    required this.monday,
    required this.parts,
    required this.picks,
    required this.questions,
    required this.lessons,
  });

  final DateTime monday;
  final List<WeekPart> parts;
  final List<WeeklyPick> picks;

  /// In the order of [picks].
  final List<QuizQuestion> questions;

  /// Lesson id → lesson, for "Read it again".
  final Map<String, Lesson> lessons;

  String partName(int question) =>
      parts.firstWhere((p) => p.id == picks[question].partId).name;
}

final openWeekProvider = Provider<DateTime>(
  (ref) => openWeek(ref.watch(nowProvider)),
);

/// The open week's test; null when too little was read for one.
final weeklyTestProvider = FutureProvider<WeeklyTest?>((ref) async {
  final monday = ref.watch(openWeekProvider);
  final progress = await ref.watch(progressProvider.future);
  final chapters = await ref.watch(recordsProvider(RecordKind.chapter).future);
  final read = [
    for (final r in progress)
      if (r.completedAt case final at? when inWeek(at, monday)) r,
  ];
  // Record keys are `<leader>.<chapter>`.
  final done = <String, Set<String>>{};
  for (final r in chapters) {
    final at = r.key.lastIndexOf('.');
    if (at <= 0 || !inWeek(r.updatedAt, monday)) continue;
    (done[r.key.substring(0, at)] ??= {}).add(r.key.substring(at + 1));
  }
  if (read.isEmpty && done.isEmpty) return null;

  final catalogue = await ref.watch(catalogueProvider.future);
  final leaders = <Leader>[];
  if (done.isNotEmpty) {
    final index = await ref.watch(leadersIndexProvider.future);
    for (final id in done.keys) {
      if (index.leader(id)?.ready ?? false) {
        leaders.add(await ref.watch(leaderProvider(id).future));
      }
    }
  }
  List<LessonRef> refsOf(Leader l) => [
    for (final c in l.chapters)
      if (done[l.id]!.contains(c.id))
        for (final card in c.cards) ?card.lesson,
  ];

  final details = <String, TitleDetail>{};
  for (final id in {
    for (final r in read) r.titleId,
    for (final l in leaders)
      for (final ref in refsOf(l)) ref.titleId,
  }) {
    // A topic that has left the app has no questions.
    if (catalogue.title(id) == null) continue;
    details[id] = await ref.watch(titleDetailProvider(id).future);
  }

  final parts = <String, WeekPart>{};
  for (final MapEntry(key: id, value: d) in details.entries) {
    final lessons = {
      for (final r in read)
        if (r.titleId == id && d.lesson(r.lessonId) != null) r.lessonId,
    };
    if (lessons.isEmpty) continue;
    parts[id] = WeekPart(
      id: id,
      name: d.summary.name,
      title: d.summary,
      lessonIds: lessons,
      lessons: lessons.length,
    );
  }
  for (final l in leaders) {
    // Napoleon the topic and Napoleon the leader are one line.
    final own = catalogue.title(l.titleId);
    final same = own != null && (own.isPerson || own.name == l.name);
    final id = same ? own.id : l.id;
    final topic = parts[id];
    parts[id] = WeekPart(
      id: id,
      name: topic?.name ?? l.name,
      title: topic?.title,
      leaderId: l.id,
      lessonIds: {
        ...?topic?.lessonIds,
        for (final r in refsOf(l))
          for (final lesson in details[r.titleId]?.lessons ?? const <Lesson>[])
            if (lesson.index == r.index) lesson.id,
      },
      lessons: topic?.lessons ?? 0,
      chapters: l.chapters.where((c) => done[l.id]!.contains(c.id)).length,
    );
  }

  final bank = <String, List<String>>{};
  final byId = <String, QuizQuestion>{};
  for (final d in details.values) {
    for (final q in d.quiz) {
      final lessonId = q.lessonId;
      if (lessonId == null) continue;
      (bank[lessonId] ??= []).add(q.id);
      byId[q.id] = q;
    }
  }
  final picks = pickWeekly(
    monday: monday,
    parts: [
      for (final p in parts.values)
        WeeklyPart(id: p.id, lessonIds: p.lessonIds),
    ],
    bank: bank,
  );
  if (picks.isEmpty) return null;
  return WeeklyTest(
    monday: monday,
    // Most read first, topics before leaders.
    parts: parts.values.toList()
      ..sort(
        (a, b) => a.lessons != b.lessons
            ? b.lessons.compareTo(a.lessons)
            : a.chapters != b.chapters
            ? b.chapters.compareTo(a.chapters)
            : a.name.compareTo(b.name),
      ),
    picks: picks,
    questions: [for (final p in picks) byId[p.questionId]!],
    lessons: {
      for (final d in details.values)
        for (final l in d.lessons) l.id: l,
    },
  );
}, retry: _noRetry);

/// The finished test of a week, by its [dayKey]. Null: not taken.
final weeklyScoreProvider = Provider.family<AsyncValue<WeeklyScore?>, String>(
  (ref, monday) => ref
      .watch(recordsProvider(RecordKind.weeklyTest))
      .whenData(
        (all) => all
            .where((r) => r.key == monday)
            .map((r) => WeeklyScore.fromJson(r.data))
            .firstOrNull,
      ),
);

/// The test being taken. Its questions stay as they were when it started,
/// even when more is read meanwhile.
@immutable
class WeeklyRun {
  const WeeklyRun(this.test, this.attempt, this.index);

  final WeeklyTest test;
  final QuizAttempt attempt;

  /// The question on screen.
  final int index;

  bool get isLast => index == attempt.total - 1;
}

class WeeklyRunController extends Notifier<WeeklyRun?> {
  @override
  WeeklyRun? build() {
    // Another account never carries on this one's test.
    ref.watch(currentUserProvider.select((u) => u?.id));
    return null;
  }

  void start(WeeklyTest test) => state = WeeklyRun(
    test,
    QuizAttempt(
      questionIds: [for (final q in test.questions) q.id],
      correctIndexes: [for (final q in test.questions) q.correctIndex],
    ),
    0,
  );

  /// False when the question already has its answer.
  bool answer(int option) {
    final run = state;
    if (run == null || !run.attempt.answer(run.index, option)) return false;
    state = WeeklyRun(run.test, run.attempt, run.index);
    return true;
  }

  void next() {
    final run = state;
    if (run == null || run.isLast) return;
    state = WeeklyRun(run.test, run.attempt, run.index + 1);
  }

  /// Stores the result under its Monday.
  Future<void> save() async {
    final run = state!;
    await ref
        .read(recordStoreProvider)
        .put(
          RecordKind.weeklyTest,
          dayKey(run.test.monday),
          WeeklyScore.of(run.test.picks, run.attempt.wrongIds).toJson(),
        );
    if (ref.mounted) state = null;
  }
}

/// Kept while the app is open, so a half finished test goes on where it
/// stopped.
final weeklyRunProvider = NotifierProvider<WeeklyRunController, WeeklyRun?>(
  WeeklyRunController.new,
);

typedef ReadAgain = ({Lesson lesson, String topic, int? page});

/// The lessons behind the missed questions of a week, each once.
final readAgainProvider = FutureProvider.family<List<ReadAgain>, String>((
  ref,
  monday,
) async {
  final wrong =
      ref.watch(weeklyScoreProvider(monday)).value?.wrongIds ??
      const <String>[];
  final out = <String, ReadAgain>{};
  for (final id in wrong) {
    final found = await ref.watch(questionProvider(id).future);
    final lesson = found?.lesson;
    if (lesson == null) continue;
    out[lesson.id] ??= (
      lesson: lesson,
      topic: found!.title.name,
      page: found.question.page,
    );
  }
  return out.values.toList();
}, retry: _noRetry);

/// Names a `parts` id of a stored result; null when it has left the app.
final partNameProvider = Provider.family<String?, String>((ref, id) {
  final catalogue = ref.watch(catalogueProvider);
  if (catalogue.value?.title(id) case final t?) return t.name;
  if (catalogue.isLoading) return null;
  return ref.watch(leadersIndexProvider).value?.leader(id)?.name;
});
