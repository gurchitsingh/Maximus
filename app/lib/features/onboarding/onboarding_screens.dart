// Onboarding (FLOW 2, APP_DETAILS 5.11): one question per screen, a progress
// bar, Back and Skip, so there is never a dead end. Needs no account.
//   1 theme and text size, 2 interests, 3 favourite leaders, 4 first
//   matches, 5 how did you find us. Then Sign up (Home when signed in).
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
import 'onboarding_controller.dart';
import 'onboarding_data.dart';

/// Shared frame: Back, "Step n of 5", progress bar, question, body, buttons.
class _StepFrame extends ConsumerStatefulWidget {
  const _StepFrame({
    required this.step,
    required this.title,
    required this.body,
    required this.primaryLabel,
    required this.onPrimary,
    this.hint,
    this.onSkip,
    this.onBack,
  });

  final OnboardingStep step;
  final String title;
  final String? hint;
  final Widget body;
  final String primaryLabel;
  final VoidCallback? onPrimary;
  final VoidCallback? onSkip;
  final VoidCallback? onBack;

  @override
  ConsumerState<_StepFrame> createState() => _StepFrameState();
}

class _StepFrameState extends ConsumerState<_StepFrame> {
  @override
  void initState() {
    super.initState();
    unawaited(ref.read(onboardingProvider.notifier).saveStep(widget.step));
  }

  @override
  Widget build(BuildContext context) {
    final _StepFrame(
      :step,
      :title,
      :hint,
      :body,
      :primaryLabel,
      :onPrimary,
      :onSkip,
      :onBack,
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
                  const SizedBox(width: 4),
                  if (onBack != null)
                    MxIconButton(
                      icon: MxIcons.chevronLeft,
                      label: 'Back',
                      onPressed: onBack,
                    )
                  else
                    const SizedBox(width: 48),
                  Expanded(
                    child: Center(
                      child: Text(
                        'Step ${step.number} of ${OnboardingStep.total}',
                        style: MxText.meta.copyWith(color: c.textMuted),
                      ),
                    ),
                  ),
                  if (onSkip != null)
                    MxTextButton(
                      label: 'Skip',
                      style: MxTextButtonStyle.skip,
                      onPressed: onSkip,
                    )
                  else
                    const SizedBox(width: 48),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: MxSpace.gutter),
              child: MxProgressBar(value: step.number / OnboardingStep.total),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 16),
                children: [
                  Semantics(
                    header: true,
                    child: Text(
                      title,
                      style: MxText.screenTitle.copyWith(color: c.text),
                    ),
                  ),
                  if (hint != null) ...[
                    const SizedBox(height: 8),
                    Text(hint, style: MxText.body.copyWith(color: c.textMuted)),
                  ],
                  const SizedBox(height: 20),
                  body,
                ],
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

// ---- 1. theme and text size ----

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
    return _StepFrame(
      step: _step,
      title: 'How do you like to read?',
      hint: 'You can change this any time in Settings.',
      primaryLabel: 'Continue',
      onPrimary: () => _go(context, _step.next),
      onSkip: () => _go(context, _step.next),
      // Signed in (after "Clear my data") there is no Welcome to return to.
      onBack: ref.watch(authControllerProvider) is SignedOut
          ? () => context.go(AuthPaths.welcome)
          : null,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('THEME', style: MxText.labelCaps.copyWith(color: c.textMuted)),
          const SizedBox(height: 10),
          SegmentedChoice<MxThemeVariant>(
            options: MxThemeVariant.values,
            value: settings.variant,
            labelOf: (v) => v.label,
            onChanged: ctrl.setVariant,
          ),
          const SizedBox(height: 28),
          Text(
            'TEXT SIZE',
            style: MxText.labelCaps.copyWith(color: c.textMuted),
          ),
          Slider(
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
          Text(
            settings.textSize.label,
            style: MxText.meta.copyWith(color: c.textMuted),
          ),
          const SizedBox(height: 16),
          Text(
            'Octavian won the civil war and was given the name Augustus.',
            style: reading.paragraph.copyWith(color: c.text),
          ),
        ],
      ),
    );
  }
}

// ---- 2. interests ----

enum _Browse { era, region }

class OnboardingInterestsScreen extends ConsumerStatefulWidget {
  const OnboardingInterestsScreen({super.key});

  @override
  ConsumerState<OnboardingInterestsScreen> createState() => _InterestsState();
}

class _InterestsState extends ConsumerState<OnboardingInterestsScreen> {
  static const _step = OnboardingStep.interests;
  _Browse _browse = _Browse.era;
  bool _full = false;

  @override
  Widget build(BuildContext context) {
    final picks = ref.watch(onboardingProvider).topics;
    final catalogue = ref.watch(catalogueProvider);
    final c = context.mx;
    final topics = [
      for (final t in catalogue.value?.titles ?? const <TitleSummary>[])
        if (t.kind == 'topic') t,
    ];
    final groups = _browse == _Browse.era
        ? OnboardingGroups.eras
        : OnboardingGroups.regions;
    String keyOf(TitleSummary t) => _browse == _Browse.era ? t.era : t.region;
    final count = picks.length;
    final ready = count >= OnboardingInterests.min;

    Widget body;
    if (catalogue.isLoading && topics.isEmpty) {
      body = const Center(child: CircularProgressIndicator());
    } else if (topics.isEmpty) {
      // Offline first run with nothing cached: never a dead end.
      body = Text(
        'Topics could not load. You can skip this step and pick later.',
        style: MxText.body.copyWith(color: c.textMuted),
      );
    } else {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SegmentedChoice<_Browse>(
            options: _Browse.values,
            value: _browse,
            labelOf: (b) => b == _Browse.era ? 'By era' : 'By region',
            onChanged: (b) => setState(() => _browse = b),
            compact: true,
          ),
          for (final g in groups.entries)
            if (topics.any((t) => keyOf(t) == g.key)) ...[
              const SizedBox(height: 20),
              Text(
                g.value.toUpperCase(),
                style: MxText.labelCaps.copyWith(color: c.textMuted),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final t in topics)
                    if (keyOf(t) == g.key)
                      _PickTile(
                        label: t.name,
                        selected: picks.contains(t.id),
                        onTap: () => _toggle(t.id),
                      ),
                ],
              ),
            ],
        ],
      );
    }

    return _StepFrame(
      step: _step,
      title: 'What are you into?',
      hint: _full
          ? 'That is $count. Tap one to swap it out.'
          : 'Pick ${OnboardingInterests.min} to ${OnboardingInterests.max}. '
                '$count picked.',
      primaryLabel: ready
          ? 'Continue'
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
    final ready = picks.length >= OnboardingLeaders.min;
    return _StepFrame(
      step: _step,
      title: 'Who do you admire?',
      hint: _full
          ? 'That is ${OnboardingLeaders.max}. Tap one to swap it out.'
          : 'Pick ${OnboardingLeaders.min} to ${OnboardingLeaders.max}. '
                '${picks.length} picked.',
      primaryLabel: ready ? 'See my matches' : 'Pick one leader',
      onPrimary: ready
          ? () async {
              await ref.read(onboardingProvider.notifier).saveLeaders();
              if (context.mounted) _go(context, _step.next);
            }
          : null,
      onSkip: () => _go(context, _step.next),
      onBack: () => _go(context, _step.previous),
      body: Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [
          for (final l in OnboardingLeaders.all)
            _PickTile(
              label: l.name,
              selected: picks.contains(l.key),
              onTap: () {
                final ok = ref
                    .read(onboardingProvider.notifier)
                    .toggleLeader(l.key);
                if (ok) MxHaptics.pick();
                setState(() => _full = !ok);
              },
            ),
        ],
      ),
    );
  }
}

/// A choice tile. It hops when picked and stays slightly larger.
class _PickTile extends StatelessWidget {
  const _PickTile({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.mx;
    final still = MediaQuery.disableAnimationsOf(context);
    return SelectionHop(
      selected: selected,
      child: AnimatedScale(
        scale: selected ? 1.04 : 1,
        duration: still ? Duration.zero : const Duration(milliseconds: 140),
        curve: Curves.easeOutBack,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: MxSpace.minTouch),
          child: MxPressable(
            onPressed: onTap,
            toggled: selected,
            semanticLabel: label,
            fill: selected ? c.accent : null,
            border: BorderSide(
              color: selected ? c.accent : c.divider,
              width: 2,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (selected) ...[
                    MxIcon(MxIcons.check, size: 18, color: c.onAccent),
                    const SizedBox(width: 6),
                  ],
                  Flexible(
                    child: Text(
                      label,
                      style: MxText.chip.copyWith(
                        color: selected ? c.onAccent : c.text,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ---- 4. first matches ----

class OnboardingMatchesScreen extends ConsumerWidget {
  const OnboardingMatchesScreen({super.key});

  static const _step = OnboardingStep.matches;
  static const _count = 6;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.mx;
    final catalogue = ref.watch(catalogueProvider).value;
    final match = ref.watch(matchProvider);
    final study = ref.watch(studyIdsProvider);
    final picks = ref.watch(onboardingProvider);
    final leaderNames = [
      for (final k in picks.leaders)
        if (OnboardingLeaders.byKey(k) != null)
          OnboardingLeaders.byKey(k)!.name,
    ];
    final titles = <TitleSummary>[
      if (catalogue != null)
        for (final id in match.order)
          if (catalogue.title(id) != null) catalogue.title(id)!,
    ].take(_count).toList();
    final sub = !match.badges
        ? 'Here are some good places to start.'
        : leaderNames.isNotEmpty
        ? 'Because you chose ${leaderNames.join(', ')}.'
        : 'Based on what you picked.';
    final width = (MediaQuery.sizeOf(context).width - 40 - 12) / 2;
    return _StepFrame(
      step: _step,
      title: 'Your first matches',
      hint: sub,
      primaryLabel: 'Continue',
      onPrimary: () => _go(context, _step.next),
      onBack: () => _go(context, _step.previous),
      body: catalogue == null
          ? Text(
              'Matches show up once the topics have loaded.',
              style: MxText.body.copyWith(color: c.textMuted),
            )
          : Wrap(
              spacing: 12,
              runSpacing: 20,
              children: [
                for (final t in titles)
                  SizedBox(
                    width: width,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _CountUp(
                          to: match.pctOf(t.id),
                          builder: (pct) => PosterCard(
                            data: posterData(t, catalogue),
                            width: width,
                            matchPercent: pct,
                          ),
                        ),
                        const SizedBox(height: 8),
                        AddButton(
                          added: study.contains(t.id),
                          onPressed: () {
                            final dao = ref.read(databaseProvider).userStateDao;
                            study.contains(t.id)
                                ? dao.removeFromStudyList(t.id)
                                : dao.addToStudyList(t.id);
                          },
                        ),
                      ],
                    ),
                  ),
              ],
            ),
    );
  }
}

// ---- 5. how did you find us ----

class OnboardingSourceScreen extends ConsumerWidget {
  const OnboardingSourceScreen({super.key});

  static const _step = OnboardingStep.source;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final answer = ref.watch(settingsMapProvider).value?[SettingKeys.foundUs];
    final ctrl = ref.read(onboardingProvider.notifier);

    // The last step: Sign up, or Home (the router's job) when signed in.
    Future<void> finish() async {
      await ctrl.finish();
      if (context.mounted && ref.read(authControllerProvider) is SignedOut) {
        context.go(AuthPaths.signUp);
      }
    }

    return _StepFrame(
      step: _step,
      title: 'How did you find us?',
      primaryLabel: 'Continue',
      onPrimary: answer == null ? null : finish,
      onSkip: finish,
      onBack: () => _go(context, _step.previous),
      body: Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [
          for (final s in FoundUs.values)
            _PickTile(
              label: s.label,
              selected: answer == s.value,
              onTap: () {
                MxHaptics.pick();
                ctrl.saveFoundUs(s);
              },
            ),
        ],
      ),
    );
  }
}

/// Counts a match % up from 0 (instant with reduced motion).
class _CountUp extends StatelessWidget {
  const _CountUp({required this.to, required this.builder});

  /// Null on a cold start: no badge.
  final int? to;
  final Widget Function(int? pct) builder;

  @override
  Widget build(BuildContext context) {
    final target = to;
    if (target == null) return builder(null);
    final still = MediaQuery.disableAnimationsOf(context);
    return TweenAnimationBuilder<int>(
      tween: IntTween(begin: still ? target : 40, end: target),
      duration: still ? Duration.zero : const Duration(milliseconds: 800),
      curve: Curves.easeOutCubic,
      builder: (_, v, _) => builder(v),
    );
  }
}
