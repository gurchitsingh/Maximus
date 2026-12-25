// What the reminder says: the person's real next lesson, in the order Home's
// "Continue" uses (opened topics, study list, best matches).
import 'package:drift/drift.dart' show BooleanExpressionOperators, OrderingTerm;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/title.dart';
import '../../data/providers.dart';
import '../../data/repositories/user_state_repository.dart';

typedef ReminderText = ({String title, String body});

/// Said when there is no lesson to name (all read, or none could be loaded).
const ReminderText plainReminder = (
  title: 'Maximus',
  body: 'Time for a little history.',
);

const _numbers = [
  'one',
  'two',
  'three',
  'four',
  'five',
  'six',
  'seven',
  'eight',
  'nine',
  'ten',
];

ReminderText lessonReminder(Lesson lesson) {
  final m = lesson.readingMinutes;
  if (m < 1) {
    return (title: lesson.heading, body: 'Your next lesson is ready.');
  }
  final n = m <= _numbers.length ? _numbers[m - 1] : '$m';
  final unit = m == 1 ? 'minute' : 'minutes';
  return (title: lesson.heading, body: 'Your next lesson takes $n $unit.');
}

Future<ReminderText> nextLessonReminder(Ref ref) async {
  try {
    final catalogue = await ref.read(catalogueProvider.future);
    final db = ref.read(databaseProvider);
    // One-off reads: the first value of a watch query can wait a long time.
    final rows =
        await (db.select(db.lessonProgress)
              ..where((t) => t.deleted.not())
              ..orderBy([
                (t) => OrderingTerm.desc(t.lastOpenedAt),
                (t) => OrderingTerm.desc(t.lessonIndex),
              ]))
            .get();
    final study = await (db.select(
      db.studyList,
    )..where((t) => t.deleted.not())).get();
    final ids = <String>{
      for (final r in rows) r.titleId,
      for (final s in study) s.titleId,
      ...ref.read(matchProvider).order,
      for (final t in catalogue.titles) t.id,
    };
    var failures = 0;
    for (final id in ids) {
      final count = catalogue.title(id)?.lessonCount ?? 0;
      if (count == 0) continue;
      final progress = TitleProgress(
        titleId: id,
        lessonCount: count,
        rows: rows,
      );
      if (progress.finished) continue;
      try {
        // Straight from the store: a provider nothing is watching stays paused
        // and its future would never finish.
        final detail = await ref.read(contentRepositoryProvider).title(id);
        if (detail.lessons.isEmpty) continue;
        return lessonReminder(progress.resumeLesson(detail.lessons));
      } catch (_) {
        // Offline and not saved: try another, but not the whole catalogue.
        if (++failures == 3) break;
      }
    }
  } catch (_) {
    // No catalogue yet.
  }
  return plainReminder;
}
