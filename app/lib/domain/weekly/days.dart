// Calendar days in local time. A day is held as UTC midnight, so adding days
// never trips over a clock change. Pure Dart.

/// The local calendar day of [t].
DateTime dayOf(DateTime t) {
  final l = t.toLocal();
  return DateTime.utc(l.year, l.month, l.day);
}

DateTime addDays(DateTime day, int n) => day.add(Duration(days: n));

/// Whole calendar days from [from] to [to].
int daysBetween(DateTime from, DateTime to) =>
    dayOf(to).difference(dayOf(from)).inDays;

/// `2026-12-21`.
String dayKey(DateTime day) => day.toIso8601String().substring(0, 10);

/// The day of a [dayKey]; null when it is not one.
DateTime? parseDay(Object? key) {
  if (key is! String || key.length != 10) return null;
  return DateTime.tryParse('${key}T00:00:00Z');
}
