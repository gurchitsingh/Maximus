// Ideas that come back (docs/LEADERS_CONTRACT.md 5): a missed question is
// asked again after 3 days, then 7, then 21, then it is done. Pure Dart.
import 'package:meta/meta.dart';

import 'days.dart';

/// Days until a question in box 1, 2 or 3 is asked again.
const recallDays = [3, 7, 21];

/// The box of a question that is done.
const recallDone = 4;

@immutable
class RecallStep {
  const RecallStep(this.box, this.due);

  /// Missed on [day]: back to the start.
  RecallStep.missed(DateTime day) : this(1, addDays(day, recallDays.first));

  static RecallStep? fromJson(Map<String, dynamic> j) {
    final box = j['box'];
    final due = parseDay(j['due']);
    return box is int && box >= 1 && box <= recallDone && due != null
        ? RecallStep(box, due)
        : null;
  }

  /// 1 to 3 waiting, 4 done.
  final int box;

  /// A calendar day (see days.dart).
  final DateTime due;

  bool get done => box >= recallDone;

  /// After an answer on [day]: right moves on, wrong starts again.
  RecallStep answered({required bool right, required DateTime day}) {
    if (!right) return RecallStep.missed(day);
    final next = box + 1;
    return next >= recallDone
        ? RecallStep(recallDone, day)
        : RecallStep(next, addDays(day, recallDays[next - 1]));
  }

  Map<String, dynamic> toJson() => {'box': box, 'due': dayKey(due)};
}

/// A question missed in a quiz or a weekly test.
@immutable
class Miss {
  const Miss(this.questionId, this.at);

  final String questionId;
  final DateTime at;
}

/// A question asked again: where it stands and when it was answered.
@immutable
class RecallEntry {
  const RecallEntry(this.questionId, this.step, this.at);

  final String questionId;
  final RecallStep step;
  final DateTime at;
}

/// Where every missed question stands. A miss after the last answer starts
/// the question again.
Map<String, RecallStep> recallSteps(
  Iterable<Miss> misses,
  Iterable<RecallEntry> entries,
) {
  final last = <String, DateTime>{};
  for (final m in misses) {
    final known = last[m.questionId];
    if (known == null || m.at.isAfter(known)) last[m.questionId] = m.at;
  }
  final out = {
    for (final MapEntry(:key, :value) in last.entries)
      key: RecallStep.missed(dayOf(value)),
  };
  for (final e in entries) {
    final missed = last[e.questionId];
    if (missed == null || !missed.isAfter(e.at)) out[e.questionId] = e.step;
  }
  return out;
}

/// The questions waiting at [now], the longest waiting first. None once one
/// was answered today: at most one a day.
List<String> dueRecalls({
  required Iterable<Miss> misses,
  required Iterable<RecallEntry> entries,
  required DateTime now,
}) {
  final today = dayOf(now);
  if (entries.any((e) => !dayOf(e.at).isBefore(today))) return const [];
  final due = [
    for (final MapEntry(:key, :value) in recallSteps(misses, entries).entries)
      if (!value.done && !value.due.isAfter(today)) (value.due, key),
  ]..sort((a, b) => a.$1 != b.$1 ? a.$1.compareTo(b.$1) : a.$2.compareTo(b.$2));
  return [for (final d in due) d.$2];
}

/// "You read this 3 days ago", from the day the lesson was finished.
String readAgo(DateTime readAt, DateTime now) =>
    switch (daysBetween(readAt, now)) {
      <= 0 => 'You read this today',
      1 => 'You read this yesterday',
      final n => 'You read this $n days ago',
    };
