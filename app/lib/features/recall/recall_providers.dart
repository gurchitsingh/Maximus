// An idea that comes back (docs/LEADERS_CONTRACT.md 5): the missed question
// that is due, and what an answer does to it.
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/db/app_database.dart';
import '../../data/providers.dart';
import '../../data/records/record_store.dart';
import '../../data/repositories/quiz_repository.dart';
import '../../domain/weekly/days.dart';
import '../../domain/weekly/recall.dart';
import '../../domain/weekly/weekly_test.dart';
import '../quiz/quiz_providers.dart';
import '../streak/streak.dart' show nowProvider;
import '../weekly/question_lookup.dart';

/// [readAt] is when the lesson was finished; null when it never was (a
/// leader's chapter led to the question).
typedef DueIdea = ({FoundQuestion found, RecallStep step, DateTime? readAt});

/// The one idea due today, or null.
final dueIdeaProvider = FutureProvider<DueIdea?>((ref) async {
  final now = ref.watch(nowProvider);
  final results = await ref.watch(quizResultsProvider.future);
  final weekly = await ref.watch(
    recordsProvider(RecordKind.weeklyTest).future,
  );
  final asked = await ref.watch(recordsProvider(RecordKind.recall).future);
  final misses = [
    for (final r in results)
      for (final id in r.missedIds) Miss(id, r.takenAt),
    for (final r in weekly)
      for (final id in WeeklyScore.fromJson(r.data)?.wrongIds ?? const [])
        Miss(id, r.updatedAt),
  ];
  final entries = [
    for (final r in asked)
      if (RecallStep.fromJson(r.data) case final step?)
        RecallEntry(r.key, step, r.updatedAt),
  ];
  final steps = recallSteps(misses, entries);

  Object? error;
  StackTrace? stack;
  for (final id in dueRecalls(misses: misses, entries: entries, now: now)) {
    final FoundQuestion? found;
    try {
      found = await ref.watch(questionProvider(id).future);
    } catch (e, s) {
      // Not on this device and no connection: another one may be.
      error ??= e;
      stack ??= s;
      continue;
    }
    if (found == null) continue;
    final progress = await ref.watch(progressProvider.future);
    return (
      found: found,
      step: steps[id]!,
      readAt: _finishedAt(progress, found.question.lessonId),
    );
  }
  if (error != null) Error.throwWithStackTrace(error, stack!);
  return null;
}, retry: (_, _) => null);

DateTime? _finishedAt(List<LessonProgressRow> progress, String? lessonId) {
  for (final r in progress) {
    if (r.lessonId == lessonId) return r.completedAt;
  }
  return null;
}

/// Moves the question on, or back to the start.
Future<void> saveRecall(WidgetRef ref, DueIdea idea, {required bool right}) =>
    ref
        .read(recordStoreProvider)
        .put(
          RecordKind.recall,
          idea.found.question.id,
          idea.step
              .answered(right: right, day: dayOf(ref.read(nowProvider)))
              .toJson(),
        );
