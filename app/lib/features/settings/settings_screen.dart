// Settings, opened from Profile: how it looks, what to learn, sound and touch,
// the account, then about.
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/router.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/theme_controller.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../../core/widgets/widgets.dart';
import '../../data/db/app_database.dart';
import '../../data/models/title.dart';
import '../../data/providers.dart';
import '../onboarding/onboarding_data.dart';
import '../reminder/reminder_scheduler.dart';
import '../reminder/reminder_sheet.dart';
import '../reminder/reminder_sync.dart';
import '../streak/streak.dart' show dailyGoalProvider;
import 'about_sheet.dart';
import 'account_section.dart';
import 'clear_data.dart';
import 'voice_sheet.dart';
import 'voices.dart';

/// Topics picked in onboarding or here, in order.
final pickedTopicIdsProvider = Provider<List<String>>(
  (ref) => [
    for (final r in ref.watch(interestsProvider).value ?? const <InterestRow>[])
      if (r.kind == 'topic_pick') r.titleId,
  ],
);

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.mx;
    final stored = ref.watch(settingsMapProvider).value ?? const {};
    final goal = ref.watch(dailyGoalProvider);
    final topics = ref.watch(pickedTopicIdsProvider);
    final reminds = ref.watch(reminderSchedulerProvider).supported;
    final reminder = parseReminderTime(stored[SettingKeys.reminderTime]);
    // Watches for "Clear my data" and sign-out, which happen on this page.
    keepReminderFresh(context);
    void write(String key, String value) =>
        ref.read(databaseProvider).settingsDao.write(key, value);
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            const MxPushedTopBar(title: 'Settings'),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.only(bottom: 24),
                children: [
                  const _Look(),
                  SettingsGroup(
                    label: 'Learning',
                    children: [
                      SettingsRow(
                        label: 'Daily goal',
                        value: goal == 1 ? '1 lesson' : '$goal lessons',
                        showArrow: true,
                        onTap: () => _showGoal(context),
                      ),
                      SettingsRow(
                        label: 'Your topics',
                        value: '${topics.length}',
                        showArrow: true,
                        onTap: () => _showTopics(context),
                      ),
                      if (reminds)
                        SettingsRow(
                          label: 'Daily reminder',
                          value: reminder == null
                              ? 'Off'
                              : reminderClock(reminder),
                          showArrow: true,
                          onTap: () => showReminderSheet(context),
                        ),
                    ],
                  ),
                  SettingsGroup(
                    label: 'Sound and touch',
                    children: [
                      SettingsRow(
                        label: 'Voice',
                        value: voiceRowValue(
                          stored[SettingKeys.voiceName] ?? '',
                          ref.watch(ttsVoicesProvider).value ?? const [],
                        ),
                        showArrow: true,
                        onTap: () => showVoiceSheet(context),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(18, 10, 18, 14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              'Voice speed',
                              style: MxText.listRow.copyWith(color: c.text),
                            ),
                            const SizedBox(height: 14),
                            SegmentedChoice<String>(
                              options: const ['0.8', '1.0', '1.2'],
                              value: stored[SettingKeys.voiceSpeed] ?? '1.0',
                              labelOf: (v) => v == '1.0' ? '1x' : '${v}x',
                              onChanged: (v) =>
                                  write(SettingKeys.voiceSpeed, v),
                            ),
                          ],
                        ),
                      ),
                      SwitchListTile(
                        contentPadding: const EdgeInsets.fromLTRB(18, 0, 12, 0),
                        title: Text(
                          'Vibration',
                          style: MxText.listRow.copyWith(color: c.text),
                        ),
                        activeThumbColor: const Color(0xFFFFFFFF),
                        activeTrackColor: c.success,
                        value: stored[SettingKeys.vibration] != 'off',
                        onChanged: (on) =>
                            write(SettingKeys.vibration, on ? 'on' : 'off'),
                      ),
                    ],
                  ),
                  const AccountSection(),
                  SettingsGroup(
                    label: 'About',
                    children: [
                      SettingsRow(
                        label: 'About Maximus',
                        value: 'Version 1.0',
                        onTap: () => showAboutSheet(context),
                      ),
                      SettingsRow(
                        label: 'Credits',
                        showArrow: true,
                        onTap: () => context.push(AppRoute.credits.path),
                      ),
                      SettingsRow(
                        label: 'Clear my data',
                        value: 'Topics, scores, settings',
                        destructive: true,
                        onTap: () => clearMyDataFlow(context, ref),
                      ),
                      if (kDebugMode)
                        SettingsRow(
                          label: 'Widget gallery',
                          value: 'Debug only',
                          onTap: () => context.push(AppRoute.gallery.path),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Dark, light or sepia as small pages, then the reading size.
class _Look extends ConsumerWidget {
  const _Look();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.mx;
    final settings = ref.watch(themeSettingsProvider);
    final ctrl = ref.read(themeSettingsProvider.notifier);
    final reading = Theme.of(context).extension<MxReading>()!;
    const sizes = MxTextSize.values;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 10),
            child: Text(
              'Look',
              style: MxText.hint.copyWith(color: c.textMuted),
            ),
          ),
          Row(
            spacing: 10,
            children: [
              for (final v in MxThemeVariant.values)
                Expanded(
                  child: _ThemeCard(
                    variant: v,
                    selected: v == settings.variant,
                    onTap: () => ctrl.setVariant(v),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.fromLTRB(18, 4, 18, 16),
            decoration: BoxDecoration(
              color: c.surface,
              borderRadius: BorderRadius.circular(MxRadius.emptyArt),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    ExcludeSemantics(
                      child: Text(
                        'A',
                        style: MxText.buttonS.copyWith(color: c.text),
                      ),
                    ),
                    Expanded(
                      child: Slider(
                        key: const Key('settings-text-size'),
                        value: sizes.indexOf(settings.textSize).toDouble(),
                        min: 0,
                        max: (sizes.length - 1).toDouble(),
                        divisions: sizes.length - 1,
                        label: settings.textSize.label,
                        semanticFormatterCallback: (v) =>
                            sizes[v.round()].label,
                        activeColor: c.accent,
                        onChanged: (v) => ctrl.setTextSize(sizes[v.round()]),
                      ),
                    ),
                    ExcludeSemantics(
                      child: Text(
                        'A',
                        style: MxText.emptyTitle.copyWith(color: c.text),
                      ),
                    ),
                  ],
                ),
                Text(
                  'Octavian won the civil war and was given the name Augustus.',
                  style: reading.paragraph.copyWith(color: c.text),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A theme as a tiny page in its own colours.
class _ThemeCard extends StatelessWidget {
  const _ThemeCard({
    required this.variant,
    required this.selected,
    required this.onTap,
  });

  final MxThemeVariant variant;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.mx;
    final its = MxTheme.build(variant).extension<MxColors>()!;
    Widget line(double width, Color color) => FractionallySizedBox(
      alignment: Alignment.centerLeft,
      widthFactor: width,
      child: Container(
        height: 6,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(3),
        ),
      ),
    );
    return MxPressable(
      onPressed: onTap,
      toggled: selected,
      semanticLabel: variant.label,
      fill: c.surface,
      borderRadius: BorderRadius.circular(MxRadius.card),
      border: BorderSide(color: selected ? c.accent : c.surface, width: 2),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 8, 8, 14),
        child: Column(
          children: [
            Container(
              height: 68,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: its.bg,
                borderRadius: BorderRadius.circular(13),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                spacing: 8,
                children: [
                  line(0.85, its.text),
                  line(0.6, its.textMuted),
                  line(0.4, its.accent),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Text(variant.label, style: MxText.segment.copyWith(color: c.text)),
          ],
        ),
      ),
    );
  }
}

Future<void> _showGoal(BuildContext context) => showMxBottomSheet<void>(
  context: context,
  useRootNavigator: true,
  builder: (_) => const _GoalSheet(),
);

class _GoalSheet extends ConsumerWidget {
  const _GoalSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.mx;
    final goal = ref.watch(dailyGoalProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Daily goal', style: MxText.emptyTitle.copyWith(color: c.text)),
        const SizedBox(height: 14),
        for (final e in OnboardingGoals.all.entries)
          Semantics(
            selected: e.key == goal,
            child: SettingsRow(
              label: OnboardingGoals.label(e.key),
              value: e.key == goal ? 'Selected' : e.value,
              onTap: () {
                ref
                    .read(databaseProvider)
                    .settingsDao
                    .write(SettingKeys.dailyGoal, '${e.key}');
                Navigator.of(context).pop();
              },
            ),
          ),
      ],
    );
  }
}

Future<void> _showTopics(BuildContext context) => showMxBottomSheet<void>(
  context: context,
  useRootNavigator: true,
  builder: (_) => const _TopicsSheet(),
);

/// The topics that steer Home and the match score. 3 to 5, as at the start.
class _TopicsSheet extends ConsumerStatefulWidget {
  const _TopicsSheet();

  @override
  ConsumerState<_TopicsSheet> createState() => _TopicsSheetState();
}

class _TopicsSheetState extends ConsumerState<_TopicsSheet> {
  late List<String> _picks = ref.read(pickedTopicIdsProvider);

  void _toggle(String id) {
    if (_picks.contains(id)) {
      setState(() => _picks = [..._picks]..remove(id));
    } else if (_picks.length < OnboardingInterests.max) {
      setState(() => _picks = [..._picks, id]);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.mx;
    final cat = ref.watch(catalogueProvider).value;
    final n = _picks.length;
    final ready = n >= OnboardingInterests.min;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Your topics', style: MxText.emptyTitle.copyWith(color: c.text)),
        const SizedBox(height: 6),
        Text(
          'Pick ${OnboardingInterests.min} to ${OnboardingInterests.max}. '
          'Home follows them.',
          style: MxText.body.copyWith(color: c.textMuted),
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final t in cat?.titles ?? const <TitleSummary>[])
              if (t.kind == 'topic')
                MxPressable(
                  onPressed: () => _toggle(t.id),
                  toggled: _picks.contains(t.id),
                  semanticLabel: t.name,
                  fill: _picks.contains(t.id) ? c.accent : c.surfaceRaised,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 17,
                    ),
                    child: Text(
                      t.name,
                      style: MxText.chip.copyWith(
                        color: _picks.contains(t.id) ? c.onAccent : c.text,
                      ),
                    ),
                  ),
                ),
          ],
        ),
        const SizedBox(height: 22),
        PrimaryButton(
          label: ready
              ? 'Save $n topics'
              : 'Pick ${OnboardingInterests.min - n} more',
          onPressed: !ready
              ? null
              : () {
                  ref
                      .read(databaseProvider)
                      .userStateDao
                      .setInterests('topic_pick', _picks);
                  Navigator.of(context).pop();
                },
        ),
      ],
    );
  }
}
