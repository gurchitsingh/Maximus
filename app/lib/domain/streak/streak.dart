// The day streak. Pure Dart: worked out from when lessons were read and
// quizzes finished, which already sync, so nothing new is stored and every
// device agrees.

enum StreakDay {
  done,

  /// Today, nothing read yet.
  today,

  /// Passed with nothing read.
  missed,

  /// Still to come this week.
  ahead,
}

class Streak {
  const Streak({
    required this.current,
    required this.best,
    required this.today,
    required this.week,
  });

  /// [activity] are the moments a lesson or quiz was finished, in any time
  /// zone; days are local calendar days.
  factory Streak.of(Iterable<DateTime> activity, DateTime now) {
    final counts = <DateTime, int>{};
    for (final a in activity) {
      final d = dayOf(a);
      counts[d] = (counts[d] ?? 0) + 1;
    }
    final today = dayOf(now);
    bool done(DateTime d) => counts.containsKey(d);

    // Today still counts as open: a streak only ends once a whole day passes.
    var day = done(today) ? today : _before(today);
    var current = 0;
    while (done(day)) {
      current++;
      day = _before(day);
    }

    var best = current;
    for (final d in counts.keys) {
      if (done(_before(d))) continue; // not the first day of its run
      var n = 0;
      for (var x = d; done(x); x = _after(x)) {
        n++;
      }
      if (n > best) best = n;
    }

    final monday = DateTime(
      today.year,
      today.month,
      today.day - today.weekday + 1,
    );
    return Streak(
      current: current,
      best: best,
      today: counts[today] ?? 0,
      week: [
        for (var i = 0; i < 7; i++)
          () {
            final d = DateTime(monday.year, monday.month, monday.day + i);
            if (done(d)) return StreakDay.done;
            if (d == today) return StreakDay.today;
            return d.isAfter(today) ? StreakDay.ahead : StreakDay.missed;
          }(),
      ],
    );
  }

  final int current;
  final int best;

  /// Lessons and quizzes finished today.
  final int today;

  /// Monday to Sunday of this week.
  final List<StreakDay> week;

  static DateTime dayOf(DateTime t) {
    final l = t.toLocal();
    return DateTime(l.year, l.month, l.day);
  }

  // Calendar arithmetic, not 24 hours: clock changes must not skip a day.
  static DateTime _before(DateTime d) => DateTime(d.year, d.month, d.day - 1);
  static DateTime _after(DateTime d) => DateTime(d.year, d.month, d.day + 1);
}
