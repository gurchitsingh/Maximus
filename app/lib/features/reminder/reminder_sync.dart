// Keeps the phone's reminder true to the saved setting: the text follows the
// next lesson, and "Clear my data" and sign-out (which remove the setting)
// cancel it.
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/db/tables/user_tables.dart' show SettingKeys;
import '../../data/providers.dart';
import 'reminder_scheduler.dart';
import 'reminder_text.dart';

/// "19:00" as hour and minute; null for "off", absent or unreadable.
({int hour, int minute})? parseReminderTime(String? stored) {
  final m = RegExp(r'^(\d{1,2}):(\d{2})$').firstMatch(stored ?? '');
  if (m == null) return null;
  final hour = int.parse(m[1]!);
  final minute = int.parse(m[2]!);
  if (hour > 23 || minute > 59) return null;
  return (hour: hour, minute: minute);
}

/// "7 pm", "7:30 am".
String reminderClock(({int hour, int minute}) t) {
  final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
  final m = t.minute == 0 ? '' : ':${t.minute.toString().padLeft(2, '0')}';
  return '$h$m ${t.hour < 12 ? 'am' : 'pm'}';
}

class ReminderSync {
  ReminderSync(this._ref);

  final Ref _ref;
  Future<void> _last = Future.value();

  /// One at a time; each run reads the setting as it is then.
  Future<void> refresh() => _last = _last.then((_) => _apply());

  Future<void> _apply() async {
    try {
      if (!_ref.mounted) return;
      final scheduler = _ref.read(reminderSchedulerProvider);
      if (!scheduler.supported) return;
      final time = parseReminderTime(
        await _ref
            .read(databaseProvider)
            .settingsDao
            .read(SettingKeys.reminderTime),
      );
      if (time == null) {
        await scheduler.cancel();
        return;
      }
      final text = await nextLessonReminder(_ref);
      await scheduler.schedule(
        hour: time.hour,
        minute: time.minute,
        title: text.title,
        body: text.body,
      );
    } catch (_) {
      // The phone refused. The next change tries again.
    }
  }
}

final reminderSyncProvider = Provider<ReminderSync>((ref) {
  final sync = ReminderSync(ref);
  void again() => unawaited(sync.refresh());
  ref.listen<String?>(
    settingsMapProvider.select((s) => s.value?[SettingKeys.reminderTime]),
    (_, _) => again(),
  );
  ref.listen(progressProvider, (_, _) => again());
  ref.listen(studyListProvider, (_, _) => again());
  ref.listen(catalogueProvider, (_, _) => again());
  // Back from the background: the time zone, the clock or the permission
  // may have changed.
  final life = AppLifecycleListener(onShow: again);
  ref.onDispose(life.dispose);
  unawaited(sync.refresh());
  return sync;
});

final _listening = Expando<bool>();

/// Starts the sync once and keeps it running for the life of the app, however
/// the screen that asked for it goes.
void keepReminderFresh(BuildContext context) {
  final container = ProviderScope.containerOf(context, listen: false);
  if (_listening[container] ?? false) return;
  _listening[container] = true;
  container.listen(reminderSyncProvider, (_, _) {});
}
