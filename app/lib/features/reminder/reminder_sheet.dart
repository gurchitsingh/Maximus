// "When should I remind you?" (picture 22). Android is asked for the
// permission only here, when the person turns the reminder on.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../../core/widgets/widgets.dart';
import '../../data/db/tables/user_tables.dart' show SettingKeys;
import '../../data/providers.dart';
import 'reminder_scheduler.dart';
import 'reminder_sync.dart';
import 'reminder_text.dart';

const _times = [
  (stored: '08:00', part: 'Morning'),
  (stored: '13:00', part: 'Lunch'),
  (stored: '19:00', part: 'Evening'),
  (stored: '22:00', part: 'Before bed'),
];

final _previewProvider = FutureProvider.autoDispose<ReminderText>(
  nextLessonReminder,
);

Future<void> showReminderSheet(BuildContext context) => showMxBottomSheet<void>(
  context: context,
  useRootNavigator: true,
  builder: (_) => const _ReminderSheet(),
);

class _ReminderSheet extends ConsumerStatefulWidget {
  const _ReminderSheet();

  @override
  ConsumerState<_ReminderSheet> createState() => _ReminderSheetState();
}

class _ReminderSheetState extends ConsumerState<_ReminderSheet> {
  late String _picked = () {
    final stored = ref
        .read(settingsMapProvider)
        .value?[SettingKeys.reminderTime];
    return _times.any((t) => t.stored == stored) ? stored! : '19:00';
  }();
  String? _problem;
  bool _busy = false;

  Future<void> _save(String value) => ref
      .read(databaseProvider)
      .settingsDao
      .write(SettingKeys.reminderTime, value);

  Future<void> _turnOn() async {
    setState(() {
      _busy = true;
      _problem = null;
    });
    final navigator = Navigator.of(context);
    var allowed = false;
    try {
      allowed = await ref.read(reminderSchedulerProvider).requestPermission();
    } catch (_) {
      // Treated as a no.
    }
    if (!mounted) return;
    if (!allowed) {
      setState(() {
        _busy = false;
        _problem =
            'Notifications are off for Maximus. Allow them in your phone’s '
            'settings, then try again.';
      });
      return;
    }
    final sync = ref.read(reminderSyncProvider);
    await _save(_picked);
    await sync.refresh();
    if (mounted) navigator.pop();
  }

  Future<void> _turnOff() async {
    final navigator = Navigator.of(context);
    final sync = ref.read(reminderSyncProvider);
    await _save('off');
    await sync.refresh();
    if (mounted) navigator.pop();
  }

  Widget _time(({String stored, String part}) t) {
    final c = context.mx;
    final on = t.stored == _picked;
    final clock = reminderClock(parseReminderTime(t.stored)!);
    final side = BorderSide(color: on ? c.accent : c.surfaceRaised, width: 2);
    return MxPressable(
      onPressed: () => setState(() => _picked = t.stored),
      selected: on,
      semanticLabel: '$clock, ${t.part}',
      fill: c.surfaceRaised,
      borderRadius: BorderRadius.circular(MxRadius.card),
      child: Container(
        constraints: const BoxConstraints(minHeight: 74),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(MxRadius.card),
          border: Border(
            top: side,
            left: side,
            right: side,
            bottom: side.copyWith(width: on ? 5 : 2),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(clock, style: MxText.cardTitle.copyWith(color: c.text)),
            Text(t.part, style: MxText.sub.copyWith(color: c.textMuted)),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.mx;
    final preview = ref.watch(_previewProvider).value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(
            'When should I remind you?',
            style: MxText.emptyTitle.copyWith(color: c.text),
          ),
        ),
        const SizedBox(height: 20),
        for (var i = 0; i < _times.length; i += 2)
          Padding(
            padding: EdgeInsets.only(top: i == 0 ? 0 : 10),
            child: Row(
              spacing: 10,
              children: [
                Expanded(child: _time(_times[i])),
                Expanded(child: _time(_times[i + 1])),
              ],
            ),
          ),
        const SizedBox(height: 20),
        if (preview != null) _Preview(preview),
        if (_problem case final p?)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Semantics(
              liveRegion: true,
              child: Text(p, style: MxText.body.copyWith(color: c.error)),
            ),
          ),
        const SizedBox(height: 22),
        PrimaryButton(
          label: 'Remind me at ${reminderClock(parseReminderTime(_picked)!)}',
          onPressed: _busy ? null : _turnOn,
        ),
        MxTextButton(
          label: 'No reminders',
          style: MxTextButtonStyle.plain,
          onPressed: _busy ? null : _turnOff,
        ),
      ],
    );
  }
}

/// The notification as it will read.
class _Preview extends StatelessWidget {
  const _Preview(this.text);

  final ReminderText text;

  @override
  Widget build(BuildContext context) {
    final c = context.mx;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: c.surfaceRaised,
        borderRadius: BorderRadius.circular(MxRadius.card),
      ),
      child: Row(
        children: [
          ExcludeSemantics(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: const ColoredBox(
                color: Color(0xFF2F5578),
                // His head and shoulders.
                child: SizedBox.square(
                  dimension: 46,
                  child: OverflowBox(
                    maxWidth: 96 * Max.aspect,
                    maxHeight: 96,
                    alignment: Alignment.topCenter,
                    child: Max(MaxPose.wave, height: 96),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  text.title,
                  style: MxText.rowTitle.copyWith(color: c.text),
                ),
                Text(text.body, style: MxText.sub.copyWith(color: c.textMuted)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
