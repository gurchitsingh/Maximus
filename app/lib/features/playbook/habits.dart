// The habits a person saved: their record joined to the leader's card.
import '../../data/models/leader.dart';
import '../../data/records/record_store.dart';

enum HabitStatus {
  fresh('new', 'not tried yet'),
  worked('worked', 'worked'),
  notYet('not_yet', 'not yet');

  const HabitStatus(this.value, this.label);

  /// As stored (docs/LEADERS_CONTRACT.md 4).
  final String value;
  final String label;
}

/// A record key, `napoleon.yours-1`.
({String leaderId, String cardId}) habitKey(String key) {
  final dot = key.indexOf('.');
  return dot < 0
      ? (leaderId: key, cardId: '')
      : (leaderId: key.substring(0, dot), cardId: key.substring(dot + 1));
}

class Habit {
  Habit(this.record, this.leader, LeaderCard card)
    : text = card.take ?? card.title;

  Habit._(this.record, this.leader, this.text);

  /// The same habit with what is stored now.
  Habit withRecord(StoredRecord r) => Habit._(r, leader, text);

  final StoredRecord record;
  final Leader leader;

  /// The words of the leader's card.
  final String text;

  String get key => record.key;

  HabitStatus get status => HabitStatus.values.firstWhere(
    (s) => s.value == record.data['status'],
    orElse: () => HabitStatus.fresh,
  );

  String get note => record.data['note'] as String? ?? '';

  /// Whether today's card still asks how it went: never tried, or not
  /// answered today and not yet working.
  bool asks(DateTime now) {
    if (status == HabitStatus.fresh) return true;
    if (status == HabitStatus.worked) return false;
    final at = record.updatedAt.toLocal();
    return at.year != now.year || at.month != now.month || at.day != now.day;
  }

  Future<void> save(RecordStore store, {HabitStatus? status, String? note}) =>
      store.put(RecordKind.habit, key, {
        'status': (status ?? this.status).value,
        'note': note ?? this.note,
      });
}

/// Today's habit: the newest one that has not worked yet, else the newest.
/// [habits] are newest first.
Habit todaysHabit(List<Habit> habits) => habits.firstWhere(
  (h) => h.status != HabitStatus.worked,
  orElse: () => habits.first,
);
