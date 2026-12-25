// The phone side of the daily reminder: one local notification that repeats
// each day. Inexact, so it needs no exact alarm permission. The plugin sets
// it again after a restart (see AndroidManifest.xml).
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

abstract interface class ReminderScheduler {
  bool get supported;

  /// Asks Android if it has to. False when the person says no.
  Future<bool> requestPermission();

  /// Replaces any earlier reminder.
  Future<void> schedule({
    required int hour,
    required int minute,
    required String title,
    required String body,
  });

  Future<void> cancel();
}

final reminderSchedulerProvider = Provider<ReminderScheduler>(
  (ref) => LocalReminderScheduler(),
);

class LocalReminderScheduler implements ReminderScheduler {
  static const _id = 1;

  final _plugin = FlutterLocalNotificationsPlugin();
  Future<void>? _ready;

  @override
  bool get supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Future<void> _init() => _ready ??= () async {
    tzdata.initializeTimeZones();
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_reminder'),
      ),
    );
  }();

  @override
  Future<bool> requestPermission() async {
    await _init();
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    return await android?.requestNotificationsPermission() ?? false;
  }

  @override
  Future<void> schedule({
    required int hour,
    required int minute,
    required String title,
    required String body,
  }) async {
    await _init();
    // The zone by name, so the time holds through clock changes.
    tz.Location? zone;
    try {
      zone = tz.getLocation(
        (await FlutterTimezone.getLocalTimezone()).identifier,
      );
    } catch (_) {
      // A zone the list does not know: the right moment in UTC instead.
    }
    final now = DateTime.now();
    final tz.TZDateTime first;
    if (zone != null) {
      final there = tz.TZDateTime.now(zone);
      var at = tz.TZDateTime(
        zone,
        there.year,
        there.month,
        there.day,
        hour,
        minute,
      );
      if (!at.isAfter(there)) {
        at = tz.TZDateTime(
          zone,
          there.year,
          there.month,
          there.day + 1,
          hour,
          minute,
        );
      }
      first = at;
    } else {
      var at = DateTime(now.year, now.month, now.day, hour, minute);
      if (!at.isAfter(now)) {
        at = DateTime(now.year, now.month, now.day + 1, hour, minute);
      }
      first = tz.TZDateTime.from(at.toUtc(), tz.UTC);
    }
    await _plugin.zonedSchedule(
      id: _id,
      title: title,
      body: body,
      scheduledDate: first,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          'daily_reminder',
          'Daily reminder',
          channelDescription: 'One reminder a day, at the time you pick.',
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }

  @override
  Future<void> cancel() async {
    await _init();
    await _plugin.cancel(id: _id);
  }
}
