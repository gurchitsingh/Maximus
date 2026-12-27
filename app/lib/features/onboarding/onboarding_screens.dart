// Onboarding: one question per screen, asked by Max, with a progress bar,
// Back and Skip, so there is never a dead end. Only the leaders have no
// Skip: everyone picks 2 or 3. Needs no account.
//   1 what the app is, 2 topics, 3 leaders, 4 daily goal, 5 look and text
//   size, 6 how did you find us, 7 the first lesson of the day. Then Sign up
//   (Home when signed in).
import 'dart:async';

import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/theme_controller.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../../core/util/haptics.dart';
import '../../core/widgets/widgets.dart';
import '../../data/db/tables/user_tables.dart' show SettingKeys;
import '../../data/models/title.dart';
import '../../data/providers.dart';
import '../auth/auth_controller.dart';
import '../auth/auth_models.dart';
import '../auth/auth_redirect.dart';
import '../shared/title_visuals.dart';
import '../streak/streak.dart' show dailyGoalProvider;
import 'onboarding_controller.dart';
import 'onboarding_data.dart';

/// Shared frame: Back, progress bar and Skip on one line; Max asking;
/// the answers; one button.
class _StepFrame extends ConsumerStatefulWidget {
  const _StepFrame({
    required this.step,
    required this.body,
    required this.primaryLabel,
    required this.onPrimary,
    this.ask,
    this.pose = MaxPose.search,
    this.onSkip,
    this.onBack,
    this.alone = false,
  });

  final OnboardingStep step;

  /// Max's question. Null leaves the whole page to [body].
  final String? ask;
  final MaxPose pose;
  final Widget body;
  final String primaryLabel;
  final VoidCallback? onPrimary;
  final VoidCallback? onSkip;
  final VoidCallback? onBack;

  /// The only step shown: no progress bar, and not a step to resume on.
  final bool alone;

  @override
  ConsumerState<_StepFrame> createState() => _StepFrameState();
}

class _StepFrameState extends ConsumerState<_StepFrame> {
  @override
  void initState() {
    super.initState();
    if (widget.alone) return;
    unawaited(ref.read(onboardingProvider.notifier).saveStep(widget.step));
  }

  @override
  Widget build(BuildContext context) {
    final _StepFrame(
      :step,
      :ask,
      :pose,
      :body,
      :primaryLabel,
      :onPrimary,
      :onSkip,
      :onBack,
      :alone,
    ) = widget;
    final c = context.mx;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            SizedBox(
              height: MxSpace.topBarHeight,
              child: Row(
                children: [
                  if (onBack != null) ...[
                    const SizedBox(width: 8),
                    MxIconButton(
                      icon: MxIcons.chevronLeft,
                      label: 'Back',
                      onPressed: onBack,
                    ),
                    const SizedBox(width: 4),
                  ] else
                    const SizedBox(width: 20),
                  Expanded(
                    child: alone
                        ? const SizedBox.shrink()
                        : StepBar(
                            current: step.number,
                            count: OnboardingStep.total,
                          ),
                  ),
                  if (onSkip != null)
                    MxTextButton(
                      label: 'Skip',
                      style: MxTextButtonStyle.skip,
                      onPressed: onSkip,
                    )
                  else
                    const SizedBox(width: 20),
                ],
              ),
            ),
            if (ask != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 20, 4),
                child: MaxSays(
                  pose,
                  height: 104,
                  child: Semantics(
                    header: true,
                    liveRegion: true,
                    child: Text(
                      ask,
                      style: MxText.rowTitleL.copyWith(
                        height: 1.35,
                        color: c.text,
                      ),
                    ),
                  ),
                ),
              ),
            Expanded(
              child: LayoutBuilder(
                builder: (context, box) => SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: (box.maxHeight - 34).clamp(0, double.infinity),
                      minWidth: double.infinity,
                    ),
                    child: body,
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: PrimaryButton(label: primaryLabel, onPressed: onPrimary),
            ),
          ],
        ),
      ),
    );
  }
}

void _go(BuildContext context, OnboardingStep? step) {
  if (step != null) context.go(step.path);
}

/// Covers of the topics picked so far, else of the best known ones.
List<PosterData> _covers(WidgetRef ref, {int count = 3}) {
  final cat = ref.watch(catalogueProvider).value;
  if (cat == null) return const [];
  final ids = {
    ...ref.watch(onboardingProvider).topics,
    for (final t in cat.titles)
      if (t.kind == 'topic') t.id,
  };
  return [
    for (final id in ids)
      if (cat.title(id) case final t?) posterData(t, cat),
  ].take(count).toList();
}

// ---- 1. what this is ----

class OnboardingStoryScreen extends ConsumerWidget {
  const OnboardingStoryScreen({super.key});

  static const _step = OnboardingStep.story;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final count = ref
        .watch(catalogueProvider)
        .value
        ?.titles
        .where((t) => t.kind == 'topic')
        .length;
    return _StepFrame(
      step: _step,
      ask: "I'm Max. You pick the topics, I bring the stories.",
      pose: MaxPose.wave,
      primaryLabel: 'Continue',
      onPrimary: () => _go(context, _step.next),
      onSkip: () => _go(context, _step.next),
      // Signed in (after "Clear my data") there is no Welcome to return to.
      onBack: ref.watch(authControllerProvider) is SignedOut
          ? () => context.go(AuthPaths.welcome)
          : null,
      body: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CoverFan(_covers(ref)),
          const SizedBox(height: 20),
          Text(
            count == null || count < 2
                ? 'Every lesson ends with one idea you keep.'
                : '$count topics. Every lesson ends with one idea you keep.',
            textAlign: TextAlign.center,
            style: MxText.bodyL.copyWith(color: context.mx.textMuted),
          ),
        ],
      ),
    );
  }
}

// ---- 2. topics ----

class OnboardingInterestsScreen extends ConsumerStatefulWidget {
  const OnboardingInterestsScreen({super.key});

  @override
  ConsumerState<OnboardingInterestsScreen> createState() => _InterestsState();
}

class _InterestsState extends ConsumerState<OnboardingInterestsScreen> {
  static const _step = OnboardingStep.interests;
  bool _full = false;

  @override
  Widget build(BuildContext context) {
    final picks = ref.watch(onboardingProvider).topics;
    final catalogue = ref.watch(catalogueProvider);
    final c = context.mx;
    final cat = catalogue.value;
    final topics = [
      for (final t in cat?.titles ?? const <TitleSummary>[])
        if (t.kind == 'topic') t,
    ];
    final count = picks.length;
    final ready = count >= OnboardingInterests.min;

    final Widget body;
    if (catalogue.isLoading && topics.isEmpty) {
      body = const Center(child: CircularProgressIndicator());
    } else if (topics.isEmpty) {
      // Offline first run with nothing cached: never a dead end.
      body = Text(
        'Topics could not load. You can skip this step and pick later.',
        style: MxText.body.copyWith(color: c.textMuted),
      );
    } else {
      final w = (MediaQuery.sizeOf(context).width - 40 - 14) / 2;
      body = Wrap(
        spacing: 14,
        runSpacing: 18,
        children: [
          for (final t in topics)
            _PickBox(
              name: t.name,
              width: w,
              selected: picks.contains(t.id),
              onTap: () => _toggle(t.id),
              child: PosterCard(data: posterData(t, cat!), width: w),
            ),
        ],
      );
    }

    return _StepFrame(
      step: _step,
      ask: _full
          ? 'That is $count. Tap one to swap it out.'
          : ready
          ? 'Good taste. Add more or carry on.'
          : 'What are you into? Pick ${OnboardingInterests.min} to '
                '${OnboardingInterests.max}.',
      pose: ready ? MaxPose.cheer : MaxPose.search,
      primaryLabel: ready
          ? 'Continue with $count'
          : 'Pick ${OnboardingInterests.min - count} more',
      onPrimary: ready
          ? () async {
              await ref.read(onboardingProvider.notifier).saveTopics();
              if (context.mounted) _go(context, _step.next);
            }
          : null,
      onSkip: () => _go(context, _step.next),
      onBack: () => _go(context, _step.previous),
      body: body,
    );
  }

  void _toggle(String id) {
    final ok = ref.read(onboardingProvider.notifier).toggleTopic(id);
    setState(() => _full = !ok);
    if (ok) {
      MxHaptics.pick();
    } else {
      SemanticsService.sendAnnouncement(
        View.of(context),
        'Five picked. Tap one to swap it out.',
        TextDirection.ltr,
      );
    }
  }
}

/// A cover or portrait that hops when picked and wears a gold tick.
class _PickBox extends StatelessWidget {
  const _PickBox({
    required this.child,
    required this.name,
    required this.width,
    required this.selected,
    required this.onTap,
  });

  final Widget child;
  final String name;
  final double width;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.mx;
    return SelectionHop(
      selected: selected,
      child: MxPressable(
        onPressed: onTap,
        toggled: selected,
        semanticLabel: name,
        borderRadius: BorderRadius.circular(MxRadius.poster(width)),
        child: Stack(
          children: [
            child,
            if (selected)
              Positioned(
                right: 10,
                top: 10,
                child: Container(
                  width: 32,
                  height: 32,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: c.accent,
                  ),
                  child: MxIcon(
                    MxIcons.check,
                    size: 18,
                    strokeWidth: 3,
                    color: c.onAccent,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ---- 3. leaders ----

class OnboardingLeadersScreen extends ConsumerStatefulWidget {
  const OnboardingLeadersScreen({super.key});

  @override
  ConsumerState<OnboardingLeadersScreen> createState() => _LeadersState();
}

class _LeadersState extends ConsumerState<OnboardingLeadersScreen> {
  static const _step = OnboardingStep.leaders;
  bool _full = false;

  @override
  Widget build(BuildContext context) {
    final picks = ref.watch(onboardingProvider).leaders;
    final missing = OnboardingLeaders.min - picks.length;
    final ready = missing <= 0;
    final alone = ref.watch(leadersOnlyProvider);
    final w = (MediaQuery.sizeOf(context).width - 40 - 14) / 2;
    return _StepFrame(
      step: _step,
      ask: _full
          ? 'That is ${OnboardingLeaders.max}. Tap one to swap it out.'
          : 'Whose mind interests you? Pick ${OnboardingLeaders.min} or '
                '${OnboardingLeaders.max}.',
      pose: ready ? MaxPose.point : MaxPose.think,
      primaryLabel: ready ? 'Continue' : 'Pick $missing more',
      onPrimary: ready
          ? () async {
              await ref.read(onboardingProvider.notifier).saveLeaders();
              // Alone, the router goes Home once the leaders are saved.
              if (!alone && context.mounted) _go(context, _step.next);
            }
          : null,
      onBack: alone ? null : () => _go(context, _step.previous),
      alone: alone,
      body: Wrap(
        spacing: 14,
        runSpacing: 18,
        children: [
          for (final l in OnboardingLeaders.all)
            _PickBox(
              name: l.name,
              width: w,
              selected: picks.contains(l.key),
              onTap: () {
                final ok = ref
                    .read(onboardingProvider.notifier)
                    .toggleLeader(l.key);
                if (ok) MxHaptics.pick();
                setState(() => _full = !ok);
              },
              child: _LeaderPortrait(leader: l, width: w),
            ),
        ],
      ),
    );
  }
}

/// A leader's portrait, the size of a topic cover, with the name on the dark
/// foot of the painting.
class _LeaderPortrait extends StatelessWidget {
  const _LeaderPortrait({required this.leader, required this.width});

  final LeaderTag leader;
  final double width;

  @override
  Widget build(BuildContext context) {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    return SizedBox(
      width: width,
      height: width * 1.5,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(MxRadius.poster(width)),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset(
              leader.portrait,
              fit: BoxFit.cover,
              cacheWidth: (width * dpr).round(),
              excludeFromSemantics: true,
            ),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.bottomCenter,
                  end: Alignment.topCenter,
                  colors: [MxFixed.scrimA(0.6), MxFixed.scrimA(0)],
                  stops: const [0, 0.45],
                ),
              ),
            ),
            Positioned(
              left: 0.06 * width,
              right: 0.06 * width,
              bottom: 0.08 * width,
              child: Text(
                leader.name,
                textAlign: TextAlign.center,
                maxLines: 3,
                textScaler: TextScaler.noScaling,
                style: MxText.cardTitle.copyWith(
                  fontSize: width * 0.105,
                  fontWeight: FontWeight.w800,
                  height: 1.12,
                  color: MxFixed.textOnArt,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One answer as a full-width row with a raised lower edge when chosen.
class _AnswerRow extends StatelessWidget {
  const _AnswerRow({
    required this.label,
    required this.selected,
    required this.onTap,
    this.note,
  });

  final String label;
  final String? note;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.mx;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: MxPressable(
        onPressed: onTap,
        toggled: selected,
        fill: c.surface,
        overlay: c.text.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(MxRadius.card),
        border: BorderSide(
          color: selected ? c.accent : c.surface,
          width: 2,
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 64),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    label,
                    style: MxText.rowTitleL.copyWith(color: c.text),
                  ),
                ),
                if (note case final note?)
                  Text(note, style: MxText.body.copyWith(color: c.textMuted)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ---- 4. daily goal ----

class OnboardingGoalScreen extends ConsumerWidget {
  const OnboardingGoalScreen({super.key});

  static const _step = OnboardingStep.goal;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final goal = ref.watch(dailyGoalProvider);
    return _StepFrame(
      step: _step,
      ask: 'How much a day feels right?',
      primaryLabel: 'Continue',
      onPrimary: () => _go(context, _step.next),
      onSkip: () => _go(context, _step.next),
      onBack: () => _go(context, _step.previous),
      body: Column(
        children: [
          for (final MapEntry(key: n, value: time)
              in OnboardingGoals.all.entries)
            _AnswerRow(
              label: OnboardingGoals.label(n),
              note: time,
              selected: goal == n,
              onTap: () {
                MxHaptics.pick();
                ref.read(onboardingProvider.notifier).saveGoal(n);
              },
            ),
        ],
      ),
    );
  }
}

// ---- 5. look and text size ----

class OnboardingThemeScreen extends ConsumerWidget {
  const OnboardingThemeScreen({super.key});

  static const _step = OnboardingStep.theme;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(themeSettingsProvider);
    final ctrl = ref.read(themeSettingsProvider.notifier);
    final c = context.mx;
    final reading = Theme.of(context).extension<MxReading>()!;
    final sizes = MxTextSize.values;
    final covers = _covers(ref);
    return _StepFrame(
      step: _step,
      ask: 'Comfortable to read?',
      pose: MaxPose.read,
      primaryLabel: 'Continue',
      onPrimary: () => _go(context, _step.next),
      onSkip: () => _go(context, _step.next),
      onBack: () => _go(context, _step.previous),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SegmentedChoice<MxThemeVariant>(
            options: MxThemeVariant.values,
            value: settings.variant,
            labelOf: (v) => v.label,
            onChanged: ctrl.setVariant,
          ),
          const SizedBox(height: 16),
          DecoratedBox(
            decoration: BoxDecoration(
              color: c.surface,
              borderRadius: BorderRadius.circular(MxRadius.card),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
              child: Row(
                children: [
                  ExcludeSemantics(
                    child: Text(
                      'A',
                      style: MxText.buttonS.copyWith(color: c.text),
                    ),
                  ),
                  Expanded(
                    child: Slider(
                      key: const Key('onboarding-text-size'),
                      value: sizes.indexOf(settings.textSize).toDouble(),
                      min: 0,
                      max: (sizes.length - 1).toDouble(),
                      divisions: sizes.length - 1,
                      label: settings.textSize.label,
                      semanticFormatterCallback: (v) => sizes[v.round()].label,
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
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'In 508 BCE Cleisthenes broke up the unlimited power of the '
            'nobility.',
            style: reading.paragraph.copyWith(color: c.text),
          ),
          if (covers.isNotEmpty) ...[
            const SizedBox(height: 20),
            Text('Your topics', style: MxText.hint.copyWith(color: c.textMuted)),
            const SizedBox(height: 10),
            Row(
              children: [
                for (final (i, d) in covers.indexed) ...[
                  if (i > 0) const SizedBox(width: 12),
                  PosterCard(data: d, width: 92),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }
}

// ---- 6. how did you find us ----

class OnboardingSourceScreen extends ConsumerWidget {
  const OnboardingSourceScreen({super.key});

  static const _step = OnboardingStep.source;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final answer = ref.watch(settingsMapProvider).value?[SettingKeys.foundUs];
    return _StepFrame(
      step: _step,
      ask: 'How did you find us?',
      primaryLabel: 'Continue',
      onPrimary: answer == null ? null : () => _go(context, _step.next),
      onSkip: () => _go(context, _step.next),
      onBack: () => _go(context, _step.previous),
      body: Column(
        children: [
          for (final s in FoundUs.values)
            _AnswerRow(
              label: s.label,
              selected: answer == s.value,
              onTap: () {
                MxHaptics.pick();
                ref.read(onboardingProvider.notifier).saveFoundUs(s);
              },
            ),
        ],
      ),
    );
  }
}

// ---- 7. the first lesson of the day ----

class OnboardingReadyScreen extends ConsumerWidget {
  const OnboardingReadyScreen({super.key});

  static const _step = OnboardingStep.ready;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.mx;
    final cover = _covers(ref, count: 1).firstOrNull;

    // The last step: Sign up, or Home (the router's job) when signed in.
    Future<void> finish() async {
      await ref.read(onboardingProvider.notifier).finish();
      if (context.mounted && ref.read(authControllerProvider) is SignedOut) {
        context.go(AuthPaths.signUp);
      }
    }

    return _StepFrame(
      step: _step,
      primaryLabel: 'Continue',
      onPrimary: finish,
      onBack: () => _go(context, _step.previous),
      body: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SizedBox(
            width: 230,
            height: 190,
            child: Stack(
              children: [
                if (cover != null)
                  Positioned(
                    right: 14,
                    top: 6,
                    child: PopIn(
                      child: Transform.rotate(
                        angle: 0.15,
                        child: PosterCard(data: cover, width: 104),
                      ),
                    ),
                  ),
                const Positioned(
                  left: 0,
                  bottom: 0,
                  child: Max(MaxPose.cheer, height: 142),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          Semantics(
            header: true,
            child: Text(
              'Your first lesson of the day',
              textAlign: TextAlign.center,
              style: MxText.lessonTitle.copyWith(color: c.text),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Two minutes, then an idea to keep.',
            textAlign: TextAlign.center,
            style: MxText.bodyL.copyWith(color: c.textMuted),
          ),
        ],
      ),
    );
  }
}
