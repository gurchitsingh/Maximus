// The weekly test (docs/LEADERS_CONTRACT.md 5): which week is open, which
// questions it asks, and the score per topic or leader. Pure Dart; "now" is
// always an argument.
import 'package:meta/meta.dart';

import 'days.dart';

const weeklyLength = 15;
const weeklyLongLength = 20;

/// Over this many lessons in the week, the test has [weeklyLongLength].
const weeklyLongAfter = 10;

/// Fewer questions than this is no test.
const weeklyMin = 5;

/// The Monday of the week whose test is open at [now]: it opens on that
/// week's Sunday and stays open until the next Sunday.
DateTime openWeek(DateTime now) {
  final today = dayOf(now);
  // Sunday is 7 and opens the week that ends today.
  final sunday = addDays(today, -(today.weekday % 7));
  return addDays(sunday, -6);
}

/// True when [t] falls in the week from [monday] to its Sunday, local time.
bool inWeek(DateTime t, DateTime monday) {
  final n = dayOf(t).difference(monday).inDays;
  return n >= 0 && n < 7;
}

/// One topic or leader of the week and the lessons its questions come from.
@immutable
class WeeklyPart {
  const WeeklyPart({required this.id, required this.lessonIds});

  final String id;
  final Set<String> lessonIds;
}

@immutable
class WeeklyPick {
  const WeeklyPick(this.questionId, this.partId);

  final String questionId;
  final String partId;
}

/// The questions of the week of [monday], or none when there are fewer than
/// [weeklyMin]. [bank] is lesson id → its question ids. The parts take turns,
/// and so do the lessons inside a part. The same week and the same reading
/// always give the same questions, whatever order they arrive in.
List<WeeklyPick> pickWeekly({
  required DateTime monday,
  required List<WeeklyPart> parts,
  required Map<String, List<String>> bank,
}) {
  final week = dayKey(monday);
  List<String> mixed(Iterable<String> ids) {
    final keyed = [for (final id in ids.toSet()) (_mix('$id|$week'), id)]
      ..sort((a, b) => a.$1 != b.$1 ? a.$1.compareTo(b.$1) : a.$2.compareTo(b.$2));
    return [for (final k in keyed) k.$2];
  }

  final byId = {for (final p in parts) p.id: p};
  final queues = [
    for (final id in mixed(byId.keys))
      (
        part: id,
        ids: _turns([
          for (final l in mixed(byId[id]!.lessonIds))
            mixed(bank[l] ?? const []),
        ]).iterator,
      ),
  ];
  final lessons = {for (final p in parts) ...p.lessonIds};
  final length = lessons.length > weeklyLongAfter
      ? weeklyLongLength
      : weeklyLength;

  final used = <String>{};
  final out = <WeeklyPick>[];
  var open = [...queues];
  while (open.isNotEmpty && out.length < length) {
    final left = [...open];
    for (final q in open) {
      if (out.length == length) break;
      // A lesson can be in two parts; its questions are asked once.
      var found = false;
      while (!found && q.ids.moveNext()) {
        if (used.add(q.ids.current)) {
          out.add(WeeklyPick(q.ids.current, q.part));
          found = true;
        }
      }
      if (!found) left.remove(q);
    }
    open = left;
  }
  return out.length < weeklyMin ? const [] : out;
}

/// First of each list, then second of each, and so on.
Iterable<String> _turns(List<List<String>> lists) sync* {
  for (var i = 0; lists.any((l) => i < l.length); i++) {
    for (final l in lists) {
      if (i < l.length) yield l[i];
    }
  }
}

/// A fixed hash: Dart's own hashCode and Random may differ between versions
/// and platforms. Stays below 2^53, so the web gives the same order.
int _mix(String s) {
  const p = 2147483647;
  var h = 7;
  for (final c in s.codeUnits) {
    h = ((h ^ c) * 48271) % p;
  }
  // Without these rounds every week would keep the same order.
  for (var i = 0; i < 3; i++) {
    h = ((h ^ (h >> 15)) * 48271) % p;
  }
  return h;
}

@immutable
class PartScore {
  const PartScore(this.id, this.right, this.total);

  final String id;
  final int right;
  final int total;

  Map<String, dynamic> toJson() => {'id': id, 'right': right, 'total': total};
}

/// A finished test, as stored under its Monday (contract 4).
@immutable
class WeeklyScore {
  const WeeklyScore({
    required this.score,
    required this.total,
    required this.parts,
    required this.wrongIds,
  });

  /// Scores [picks] by the missed ids. Best part first.
  factory WeeklyScore.of(List<WeeklyPick> picks, Iterable<String> wrongIds) {
    final wrong = wrongIds.toSet();
    final parts = <String, (int, int)>{};
    for (final p in picks) {
      final (right, total) = parts[p.partId] ?? (0, 0);
      parts[p.partId] = (
        right + (wrong.contains(p.questionId) ? 0 : 1),
        total + 1,
      );
    }
    final missed = [
      for (final p in picks)
        if (wrong.contains(p.questionId)) p.questionId,
    ];
    final order = parts.keys.toList();
    return WeeklyScore(
      score: picks.length - missed.length,
      total: picks.length,
      parts: [
        for (final MapEntry(:key, :value) in parts.entries)
          PartScore(key, value.$1, value.$2),
      ]..sort((a, b) {
          final byShare = (b.right * a.total).compareTo(a.right * b.total);
          return byShare != 0
              ? byShare
              : order.indexOf(a.id).compareTo(order.indexOf(b.id));
        }),
      wrongIds: missed,
    );
  }

  /// Null when the record is not a finished test.
  static WeeklyScore? fromJson(Map<String, dynamic> j) {
    if (j case {'score': final int score, 'total': final int total}
        when total > 0) {
      return WeeklyScore(
        score: score,
        total: total,
        parts: [
          for (final p in j['parts'] as List? ?? const [])
            if (p case {
              'id': final String id,
              'right': final int right,
              'total': final int of,
            } when of > 0)
              PartScore(id, right, of),
        ],
        wrongIds: [
          for (final id in j['wrong_ids'] as List? ?? const [])
            if (id is String) id,
        ],
      );
    }
    return null;
  }

  final int score;
  final int total;
  final List<PartScore> parts;
  final List<String> wrongIds;

  double get share => score / total;

  Map<String, dynamic> toJson() => {
    'score': score,
    'total': total,
    'parts': [for (final p in parts) p.toJson()],
    'wrong_ids': wrongIds,
  };
}

/// The line under the score.
String weeklyLine(WeeklyScore s) => s.score == s.total
    ? 'Every answer right.'
    : switch (s.share) {
        >= 0.7 => 'A strong week.',
        >= 0.5 => 'A good week, with a few to look at again.',
        _ => 'Read a few of these again.',
      };
