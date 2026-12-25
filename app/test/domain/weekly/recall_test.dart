import 'package:flutter_test/flutter_test.dart';
import 'package:maximus/domain/weekly/days.dart';
import 'package:maximus/domain/weekly/recall.dart';

DateTime _d(int day, [int hour = 12]) => DateTime(2026, 12, day, hour);

List<String> _due(
  int day, {
  List<Miss> misses = const [],
  List<RecallEntry> entries = const [],
}) => dueRecalls(misses: misses, entries: entries, now: _d(day));

void main() {
  test('3, 7, 21 days, then done', () {
    var s = RecallStep.missed(dayOf(_d(1, 23)));
    expect((s.box, dayKey(s.due)), (1, '2026-12-04'));
    s = s.answered(right: true, day: s.due);
    expect((s.box, dayKey(s.due)), (2, '2026-12-11'));
    s = s.answered(right: true, day: s.due);
    expect((s.box, dayKey(s.due)), (3, '2027-01-01'));
    s = s.answered(right: true, day: s.due);
    expect((s.box, s.done), (4, true));
  });

  test('wrong starts it again', () {
    final s = RecallStep(3, dayOf(_d(20))).answered(
      right: false,
      day: dayOf(_d(20)),
    );
    expect((s.box, dayKey(s.due)), (1, '2026-12-23'));
  });

  test('a missed question waits three days', () {
    final misses = [Miss('q', _d(1, 23))];
    expect(_due(3, misses: misses), isEmpty);
    expect(_due(4, misses: misses), ['q']);
    expect(_due(9, misses: misses), ['q']);
  });

  test('longest waiting first', () {
    expect(_due(9, misses: [Miss('b', _d(3)), Miss('a', _d(2))]), ['a', 'b']);
  });

  test('none after one was answered today', () {
    final misses = [Miss('a', _d(1)), Miss('b', _d(1))];
    final entries = [RecallEntry('a', RecallStep(2, dayOf(_d(13))), _d(6, 1))];
    expect(_due(6, misses: misses, entries: entries), isEmpty);
    expect(_due(7, misses: misses, entries: entries), ['b']);
  });

  test('missed again later starts again, done or not', () {
    final entries = [RecallEntry('a', RecallStep(4, dayOf(_d(5))), _d(5))];
    expect(_due(20, misses: [Miss('a', _d(1))], entries: entries), isEmpty);
    final misses = [Miss('a', _d(1)), Miss('a', _d(10))];
    expect(_due(12, misses: misses, entries: entries), isEmpty);
    expect(_due(13, misses: misses, entries: entries), ['a']);
  });

  test('a stored step is read back; a broken one is not', () {
    final s = RecallStep.fromJson(const {'box': 2, 'due': '2026-12-28'})!;
    expect(s.toJson(), {'box': 2, 'due': '2026-12-28'});
    expect(RecallStep.fromJson(const {'box': 9, 'due': '2026-12-28'}), isNull);
    expect(RecallStep.fromJson(const {'box': 1, 'due': 'soon'}), isNull);
  });

  test('readAgo counts calendar days', () {
    expect(readAgo(_d(4, 23), _d(7, 1)), 'You read this 3 days ago');
    expect(readAgo(_d(6, 23), _d(7, 1)), 'You read this yesterday');
    expect(readAgo(_d(7, 1), _d(7, 2)), 'You read this today');
  });
}
