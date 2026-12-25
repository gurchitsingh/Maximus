import 'package:flutter_test/flutter_test.dart';
import 'package:maximus/domain/weekly/days.dart';
import 'package:maximus/domain/weekly/weekly_test.dart';

final _monday = DateTime.utc(2026, 12, 21);

/// [lessons] lessons of [each] questions: `a.l1` has `a.l1.q1`...
(WeeklyPart, Map<String, List<String>>) _part(String id, int lessons, int each) {
  final ids = [for (var l = 1; l <= lessons; l++) '$id.l$l'];
  return (
    WeeklyPart(id: id, lessonIds: ids.toSet()),
    {
      for (final l in ids) l: [for (var q = 1; q <= each; q++) '$l.q$q'],
    },
  );
}

List<WeeklyPick> _pick(
  List<(WeeklyPart, Map<String, List<String>>)> parts, {
  DateTime? monday,
}) => pickWeekly(
  monday: monday ?? _monday,
  parts: [for (final p in parts) p.$1],
  bank: {for (final p in parts) ...p.$2},
);

List<String> _ids(List<WeeklyPick> picks) => [
  for (final p in picks) p.questionId,
];

void main() {
  group('openWeek', () {
    test('opens on Sunday and stays until the next Sunday', () {
      // Sunday 27 December 2026.
      expect(dayKey(openWeek(DateTime(2026, 12, 27))), '2026-12-21');
      expect(dayKey(openWeek(DateTime(2026, 12, 27, 23, 59))), '2026-12-21');
      expect(dayKey(openWeek(DateTime(2026, 12, 28))), '2026-12-21');
      expect(dayKey(openWeek(DateTime(2027, 1, 2, 23, 59))), '2026-12-21');
      expect(dayKey(openWeek(DateTime(2027, 1, 3))), '2026-12-28');
    });

    test('on Saturday this week is not open yet', () {
      expect(dayKey(openWeek(DateTime(2026, 12, 26, 23))), '2026-12-14');
    });
  });

  test('inWeek runs from Monday 00:00 to Sunday 24:00, local time', () {
    expect(inWeek(DateTime(2026, 12, 20, 23, 59), _monday), isFalse);
    expect(inWeek(DateTime(2026, 12, 21), _monday), isTrue);
    expect(inWeek(DateTime(2026, 12, 27, 23, 59), _monday), isTrue);
    expect(inWeek(DateTime(2026, 12, 28), _monday), isFalse);
    // A stored UTC time counts on its local day.
    expect(inWeek(DateTime(2026, 12, 21, 0, 30).toUtc(), _monday), isTrue);
  });

  group('pickWeekly', () {
    test('15 questions, shared out between parts and lessons', () {
      final picks = _pick([_part('a', 3, 6), _part('b', 2, 6), _part('c', 1, 6)]);
      expect(picks, hasLength(15));
      expect(_ids(picks).toSet(), hasLength(15));
      for (final id in ['a', 'b', 'c']) {
        expect(picks.where((p) => p.partId == id), hasLength(5));
      }
      for (final l in ['a.l1', 'a.l2', 'a.l3']) {
        expect(
          _ids(picks).where((q) => q.startsWith('$l.')).length,
          inInclusiveRange(1, 2),
        );
      }
    });

    test('20 only over 10 lessons', () {
      expect(_pick([_part('a', 10, 6)]), hasLength(15));
      expect(_pick([_part('a', 11, 6)]), hasLength(20));
    });

    test('fewer when there are fewer, none under 5', () {
      expect(_pick([_part('a', 1, 7)]), hasLength(7));
      expect(_pick([_part('a', 1, 5)]), hasLength(5));
      expect(_pick([_part('a', 1, 4)]), isEmpty);
      expect(_pick([]), isEmpty);
    });

    test('the same week gives the same questions in any order', () {
      final a = _part('a', 3, 6), b = _part('b', 4, 6);
      final flipped = pickWeekly(
        monday: _monday,
        parts: [
          b.$1,
          WeeklyPart(id: 'a', lessonIds: a.$1.lessonIds.toList().reversed.toSet()),
        ],
        bank: {
          for (final e in {...b.$2, ...a.$2}.entries)
            e.key: e.value.reversed.toList(),
        },
      );
      expect(_ids(flipped), _ids(_pick([a, b])));
    });

    test('another week mixes them again', () {
      final a = _part('a', 5, 6);
      expect(
        _ids(_pick([a], monday: DateTime.utc(2026, 12, 28))),
        isNot(_ids(_pick([a]))),
      );
    });

    test('a lesson in two parts is asked once', () {
      final a = _part('a', 2, 4);
      final picks = pickWeekly(
        monday: _monday,
        parts: [a.$1, const WeeklyPart(id: 'leader', lessonIds: {'a.l1'})],
        bank: a.$2,
      );
      expect(_ids(picks).toSet(), hasLength(8));
      expect(picks, hasLength(8));
      expect(picks.where((p) => p.partId == 'leader'), isNotEmpty);
    });
  });

  test('scores each part, best first, and survives storage', () {
    const picks = [
      WeeklyPick('a1', 'a'),
      WeeklyPick('b1', 'b'),
      WeeklyPick('a2', 'a'),
      WeeklyPick('b2', 'b'),
    ];
    final s = WeeklyScore.fromJson(WeeklyScore.of(picks, ['a2']).toJson())!;
    expect((s.score, s.total), (3, 4));
    expect([for (final p in s.parts) (p.id, p.right, p.total)], [
      ('b', 2, 2),
      ('a', 1, 2),
    ]);
    expect(s.wrongIds, ['a2']);
    expect(weeklyLine(s), 'A strong week.');
    expect(WeeklyScore.fromJson(const {}), isNull);
  });
}
