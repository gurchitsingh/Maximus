// The streak on screen: the flame button in the Home bar and its sheet
// (this week, today's goal, the best run).
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../../core/widgets/widgets.dart';
import '../../data/db/app_database.dart';
import '../../data/db/tables/user_tables.dart' show SettingKeys;
import '../../data/providers.dart';
import '../../domain/streak/streak.dart';
import '../quiz/quiz_providers.dart';

const flameColor = Color(0xFFF0A04B);

/// The current moment for day-based things. The tab shell refreshes it when
/// the app comes back to the front, so a new day shows at once.
final nowProvider = Provider<DateTime>((_) => DateTime.now());

final streakProvider = Provider<Streak>((ref) {
  final progress =
      ref.watch(progressProvider).value ?? const <LessonProgressRow>[];
  final quizzes =
      ref.watch(quizResultsProvider).value ?? const <QuizResultRow>[];
  return Streak.of([
    for (final r in progress) ?r.completedAt,
    for (final r in quizzes) r.takenAt,
  ], ref.watch(nowProvider));
});

/// Lessons a day, chosen in onboarding or Settings. 1 until then.
final dailyGoalProvider = Provider<int>(
  (ref) =>
      int.tryParse(
        ref.watch(settingsMapProvider).value?[SettingKeys.dailyGoal] ?? '',
      ) ??
      1,
);

String daysInARow(int n) => n == 1 ? 'day in a row' : 'days in a row';

/// Flame and number. Grey until something is read today.
class StreakButton extends ConsumerWidget {
  const StreakButton({super.key, required this.onStart});

  /// "Do today's lesson" in the sheet.
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(streakProvider);
    final c = context.mx;
    return MxPressable(
      semanticLabel: 'Streak, ${s.current} ${daysInARow(s.current)}',
      onPressed: () => showMxBottomSheet<void>(
        context: context,
        useRootNavigator: true,
        builder: (_) => StreakSheet(onStart: onStart),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: MxSpace.minTouch),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              MxIcon(
                MxIcons.flame,
                size: 22,
                color: s.today > 0 ? flameColor : c.textMuted,
              ),
              const SizedBox(width: 7),
              Text(
                '${s.current}',
                style: MxText.buttonM.copyWith(color: c.text),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class StreakSheet extends ConsumerWidget {
  const StreakSheet({super.key, required this.onStart});

  final VoidCallback onStart;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(streakProvider);
    final goal = ref.watch(dailyGoalProvider);
    final c = context.mx;
    final lit = s.today > 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: MxIcon(
            MxIcons.flame,
            size: 84,
            color: lit ? flameColor : c.textMuted,
          ),
        ),
        const SizedBox(height: 14),
        Text(
          '${s.current}',
          textAlign: TextAlign.center,
          style: MxText.scoreXL.copyWith(color: c.text),
        ),
        const SizedBox(height: 6),
        Text(
          daysInARow(s.current),
          textAlign: TextAlign.center,
          style: MxText.rowTitleL.copyWith(color: c.text),
        ),
        const SizedBox(height: 24),
        StreakWeek(week: s.week),
        const SizedBox(height: 22),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: c.bg,
            borderRadius: BorderRadius.circular(MxRadius.card),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Today',
                      style: MxText.rowTitle.copyWith(color: c.text),
                    ),
                  ),
                  Text(
                    '${s.today} of $goal ${goal == 1 ? 'lesson' : 'lessons'}',
                    style: MxText.body.copyWith(color: c.textMuted),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              MxProgressBar(value: s.today / goal, fill: c.success),
            ],
          ),
        ),
        if (s.best > 0) ...[
          const SizedBox(height: 16),
          Text(
            s.best > s.current
                ? 'Your best is ${s.best} ${s.best == 1 ? 'day' : 'days'}. '
                      'It stays, even if you miss one.'
                : 'This is your longest run so far.',
            textAlign: TextAlign.center,
            style: MxText.body.copyWith(color: c.textMuted),
          ),
        ],
        const SizedBox(height: 18),
        if (s.today < goal)
          PrimaryButton(
            label: "Do today's lesson",
            onPressed: () {
              Navigator.of(context).pop();
              onStart();
            },
          )
        else
          SecondaryButton(
            label: 'Done for today',
            onPressed: () => Navigator.of(context).pop(),
          ),
      ],
    );
  }
}

/// Mon to Sun: ticks for days read, a ring on today.
class StreakWeek extends StatelessWidget {
  const StreakWeek({super.key, required this.week});

  final List<StreakDay> week;

  static const names = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  @override
  Widget build(BuildContext context) {
    final c = context.mx;
    final done = week.where((d) => d == StreakDay.done).length;
    return Semantics(
      label: '$done of 7 days this week',
      excludeSemantics: true,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          for (final (i, d) in week.indexed)
            Expanded(
              child: Column(
                children: [
                  Text(
                    names[i],
                    maxLines: 1,
                    style: MxText.caption.copyWith(
                      color: d == StreakDay.today ? c.text : c.textMuted,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    width: 36,
                    height: 36,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: d == StreakDay.done ? flameColor : c.surfaceRaised,
                      border: d == StreakDay.today
                          ? Border.all(color: flameColor, width: 2)
                          : null,
                    ),
                    child: d == StreakDay.done
                        ? MxIcon(
                            MxIcons.check,
                            size: 18,
                            strokeWidth: 3,
                            color: MxColors.dark.onAccent,
                          )
                        : null,
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
