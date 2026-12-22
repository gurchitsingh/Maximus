import 'package:flutter_test/flutter_test.dart';
import 'package:maximus/domain/streak/streak.dart';

void main() {
  // A Tuesday.
  final now = DateTime(2026, 12, 22, 19);
  DateTime ago(int days, [int hour = 12]) =>
      DateTime(2026, 12, 22 - days, hour);

  test('nothing read: zero, and the week shows today open', () {
    final s = Streak.of(const [], now);
    expect((s.current, s.best, s.today), (0, 0, 0));
    expect(s.week, [
      StreakDay.missed,
      StreakDay.today,
      for (var i = 0; i < 5; i++) StreakDay.ahead,
    ]);
  });

  test('yesterday keeps the streak alive until today ends', () {
    final s = Streak.of([ago(1), ago(2)], now);
    expect(s.current, 2);
    expect(s.today, 0);
    expect(s.week.first, StreakDay.done);
    expect(s.week[1], StreakDay.today);
  });

  test('several lessons in one day are one day', () {
    final s = Streak.of([ago(0, 8), ago(0, 9), ago(1)], now);
    expect(s.current, 2);
    expect(s.today, 2);
    expect(s.week[1], StreakDay.done);
  });

  test('a missed day ends it, and the best stays', () {
    final s = Streak.of([ago(0), ago(3), ago(4), ago(5), ago(6)], now);
    expect(s.current, 1);
    expect(s.best, 4);
  });

  test('runs across a month end and either side of midnight', () {
    final s = Streak.of([
      DateTime(2026, 11, 30, 23, 59),
      DateTime(2026, 12, 1, 0, 1),
      DateTime(2026, 12, 2, 6),
    ], DateTime(2026, 12, 2, 7));
    expect(s.current, 3);
  });
}
