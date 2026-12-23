import 'package:flutter_test/flutter_test.dart';
import 'package:maximus/domain/achievements/achievements.dart';

void main() {
  test('nothing read earns nothing', () {
    expect(
      Achievement.values.where((a) => a.earned(const ReadingStats())),
      isEmpty,
    );
  });

  test('progress stops at the goal', () {
    const s = ReadingStats(lessons: 12, bestStreak: 3, savedFacts: 4);
    expect(Achievement.tenLessons.progress(s), 10);
    expect(Achievement.tenLessons.earned(s), isTrue);
    expect(Achievement.fiftyLessons.progress(s), 12);
    expect(Achievement.threeDays.earned(s), isTrue);
    expect(Achievement.week.earned(s), isFalse);
    expect(Achievement.collector.progress(s), 4);
  });
}
