// Profile: who you are, the ideas you have collected, your streak, badges and
// quiz scores. Settings opens from the gear.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/router.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../../core/widgets/widgets.dart';
import '../../data/db/app_database.dart';
import '../../data/providers.dart';
import '../../domain/achievements/achievements.dart';
import '../auth/auth_controller.dart' show currentUserProvider;
import '../ideas/ideas.dart' show isIdeaId;
import '../quiz/quiz_providers.dart';
import '../quiz/quiz_scores.dart';
import '../shared/title_visuals.dart';
import '../streak/streak.dart';

const _months = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

final readingStatsProvider = Provider<ReadingStats>((ref) {
  final progress =
      ref.watch(progressProvider).value ?? const <LessonProgressRow>[];
  final quizzes =
      ref.watch(quizResultsProvider).value ?? const <QuizResultRow>[];
  final facts = ref.watch(feedStateProvider).value ?? const <FeedStateRow>[];
  final done = progress.where((r) => r.completedAt != null).toList();
  final started = {for (final r in done) r.titleId};
  return ReadingStats(
    lessons: done.length,
    topicsStarted: started.length,
    topicsFinished: started
        .where((id) => ref.watch(titleProgressProvider(id)).finished)
        .length,
    quizzes: quizzes.length,
    perfectQuizzes: quizzes
        .where((q) => q.total > 0 && q.score == q.total)
        .length,
    savedFacts: facts.where((f) => f.saved && !isIdeaId(f.factId)).length,
    bestStreak: ref.watch(streakProvider).best,
  );
});

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.mx;
    final user = ref.watch(currentUserProvider);
    final stats = ref.watch(readingStatsProvider);
    final streak = ref.watch(streakProvider);
    final name = (user?.displayName ?? '').trim();
    final hasScores = ref.watch(quizTilesProvider).isNotEmpty;
    final opened = [
      for (final r
          in ref.watch(progressProvider).value ?? const <LessonProgressRow>[])
        r.lastOpenedAt.toLocal(),
    ]..sort();
    final since = opened.firstOrNull;

    return SingleChildScrollView(
      primary: false,
      padding: EdgeInsets.only(bottom: MxNavBar.clearance(context)),
      child: Column(
        children: [
        _Header(
          name: name.isEmpty ? 'Your profile' : name,
          line: since == null
              ? 'Your first lesson starts it all'
              : 'Reading since ${since.day} ${_months[since.month - 1]}',
        ),
        const SizedBox(height: 26),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              MxPressable(
                onPressed: () => context.push(AppRoute.myTopics.path),
                semanticLabel: 'My topics, ${stats.lessons} ideas collected',
                borderRadius: BorderRadius.circular(MxRadius.sheet),
                child: _Collected(lessons: stats.lessons),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  for (final (i, (value, label)) in [
                    (streak.current, 'day streak'),
                    (streak.best, 'best streak'),
                    (stats.topicsStarted, 'topics'),
                  ].indexed) ...[
                    if (i > 0) const SizedBox(width: 12),
                    Expanded(
                      child: _Stat(value: value, label: label),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.fromLTRB(12, 18, 12, 18),
                decoration: BoxDecoration(
                  color: c.surface,
                  borderRadius: BorderRadius.circular(MxRadius.emptyArt),
                ),
                child: StreakWeek(week: streak.week),
              ),
            ],
          ),
        ),
        const SizedBox(height: 34),
        SectionHeader(
          title: 'Badges',
          trailing: Text(
            '${Achievement.values.where((a) => a.earned(stats)).length}'
            ' of ${Achievement.values.length}',
            style: MxText.body.copyWith(color: c.textMuted),
          ),
        ),
        const SizedBox(height: 14),
        _Badges(stats: stats),
        if (hasScores) ...[
          const SizedBox(height: 34),
          const SectionHeader(title: 'Your quiz scores'),
          const SizedBox(height: MxSpace.headingToContent),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 20),
            child: QuizScores(),
          ),
        ],
      ],
      ),
    );
  }
}

/// A shallow dome with Max at its foot, like a stage.
class _Header extends StatelessWidget {
  const _Header({required this.name, required this.line});

  final String name;
  final String line;

  @override
  Widget build(BuildContext context) {
    final c = context.mx;
    final top = MediaQuery.paddingOf(context).top;
    return Column(
      children: [
        SizedBox(
          width: double.infinity,
          height: top + 176,
          child: Stack(
            alignment: Alignment.bottomCenter,
            children: [
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                bottom: 52,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: c.surface,
                    borderRadius: BorderRadius.vertical(
                      bottom: Radius.elliptical(
                        MediaQuery.sizeOf(context).width / 2,
                        46,
                      ),
                    ),
                  ),
                ),
              ),
              Container(
                width: 104,
                height: 104,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFF2E4A62),
                  border: Border.all(
                    color: c.bg,
                    width: 5,
                    strokeAlign: BorderSide.strokeAlignOutside,
                  ),
                ),
                child: OverflowBox(
                  maxWidth: 200,
                  maxHeight: 200,
                  alignment: Alignment.topCenter,
                  // His face, not his middle, in the centre.
                  child: Transform.translate(
                    offset: const Offset(11, 2),
                    child: const Max(MaxPose.wave, height: 172),
                  ),
                ),
              ),
              Positioned(
                top: top + 8,
                right: 12,
                child: MxIconButton(
                  icon: MxIcons.settings,
                  label: 'Settings',
                  onPressed: () => context.push(AppRoute.settings.path),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            children: [
              Text(
                name,
                textAlign: TextAlign.center,
                style: MxText.emptyTitle.copyWith(color: c.text),
              ),
              const SizedBox(height: 4),
              Text(
                line,
                textAlign: TextAlign.center,
                style: MxText.body.copyWith(color: c.textMuted),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Covers of the last three topics read, fanned out, over the number of
/// ideas: one per finished lesson.
class _Collected extends ConsumerWidget {
  const _Collected({required this.lessons});

  final int lessons;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.mx;
    final cat = ref.watch(catalogueProvider).value;
    final recent = {
      for (final r
          in ref.watch(progressProvider).value ?? const <LessonProgressRow>[])
        if (r.completedAt != null) r.titleId,
    };
    final covers = [
      for (final id in recent)
        if (cat?.title(id) case final t?) posterData(t, cat!),
    ].take(3).toList();
    final has = covers.isNotEmpty;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(MxRadius.sheet),
      ),
      child: Column(
        children: [
          ExcludeSemantics(
            child: SizedBox(
              height: has ? 250 : 150,
              child: has
                  ? Stack(
                      alignment: Alignment.center,
                      children: [
                        for (final (i, d) in covers.indexed.toList().reversed)
                          // They open from one pile.
                          PlayOnce(
                            delay: const Duration(milliseconds: 150),
                            duration: const Duration(milliseconds: 650),
                            curve: Curves.easeOutBack,
                            child: PosterCard(
                              data: d,
                              width: i == 0 ? 132 : 112,
                            ),
                            builder: (_, t, child) => Transform.translate(
                              offset: Offset(
                                // Two covers lean on each other; three fan
                                // out.
                                t *
                                    (covers.length == 2
                                        ? const [44.0, -52.0][i]
                                        : const [0.0, -88.0, 88.0][i]),
                                const [8.0, 18.0, 18.0][i],
                              ),
                              child: Transform.rotate(
                                angle: t * const [-0.09, -0.2, 0.16][i],
                                child: child,
                              ),
                            ),
                          ),
                      ],
                    )
                  : const Center(child: Max(MaxPose.search, height: 126)),
            ),
          ),
          Container(
            width: double.infinity,
            color: c.surface,
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 22),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                CountUp(
                  value: lessons,
                  builder: (_, n) => Text(
                    '$n',
                    style: MxText.display.copyWith(color: c.text),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(
                      lessons == 0
                          ? 'ideas so far. Each lesson leaves you one.'
                          : lessons == 1
                          ? 'idea collected'
                          : 'ideas collected',
                      style: MxText.body.copyWith(color: c.textMuted),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label});

  final int value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final c = context.mx;
    return MergeSemantics(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 16),
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: BorderRadius.circular(MxRadius.card),
        ),
        child: Column(
          children: [
            Text(
              '$value',
              style: MxText.screenTitle.copyWith(color: c.text),
            ),
            const SizedBox(height: 6),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                maxLines: 1,
                style: MxText.sub.copyWith(
                  fontWeight: FontWeight.w400,
                  color: c.textMuted,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One colour and one drawing per badge.
(Color, MxIcons) _look(Achievement a) => switch (a) {
  Achievement.firstLesson => (const Color(0xFF3F8F6B), MxIcons.book),
  Achievement.threeDays => (const Color(0xFFD9803A), MxIcons.flame),
  Achievement.tenLessons => (const Color(0xFF4A66C4), MxIcons.shelf),
  Achievement.firstQuiz => (const Color(0xFF8A5CC2), MxIcons.quiz),
  Achievement.perfectQuiz => (const Color(0xFFC79A3B), MxIcons.trophy),
  Achievement.threeTopics => (const Color(0xFF2F8C93), MxIcons.explore),
  Achievement.week => (const Color(0xFFC9503C), MxIcons.flame),
  Achievement.firstTopic => (const Color(0xFF55803A), MxIcons.check),
  Achievement.collector => (const Color(0xFFB4556F), MxIcons.bookmark),
  Achievement.fiftyLessons => (const Color(0xFF3B6EA5), MxIcons.shelf),
};

class _Badges extends StatelessWidget {
  const _Badges({required this.stats});

  final ReadingStats stats;

  @override
  Widget build(BuildContext context) {
    final c = context.mx;
    // Earned first, then the closest to being earned.
    final order = [...Achievement.values]
      ..sort((a, b) {
        double part(Achievement x) => x.progress(stats) / x.goal;
        final d = part(b).compareTo(part(a));
        return d != 0 ? d : a.index.compareTo(b.index);
      });
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final a in order)
            Padding(
              padding: const EdgeInsets.only(right: 14),
              child: MxPressable(
                borderRadius: BorderRadius.circular(MxRadius.card),
                semanticLabel: a.earned(stats)
                    ? '${a.label}, earned'
                    : '${a.label}, ${a.progress(stats)} of ${a.goal}',
                onPressed: () => showMxBottomSheet<void>(
                  context: context,
                  useRootNavigator: true,
                  builder: (_) => _BadgeSheet(badge: a, stats: stats),
                ),
                child: SizedBox(
                  width: 96,
                  child: Column(
                    children: [
                      const SizedBox(height: 4),
                      _Medal(badge: a, earned: a.earned(stats), size: 78),
                      const SizedBox(height: 10),
                      Text(
                        a.label,
                        maxLines: 2,
                        textAlign: TextAlign.center,
                        style: MxText.sub.copyWith(
                          height: 1.25,
                          color: a.earned(stats) ? c.text : c.textMuted,
                        ),
                      ),
                      const SizedBox(height: 4),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Medal extends StatelessWidget {
  const _Medal({required this.badge, required this.earned, required this.size});

  final Achievement badge;
  final bool earned;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.mx;
    final (color, icon) = _look(badge);
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: earned ? color : c.surface,
        border: Border.all(
          color: earned ? Color.lerp(color, Colors.white, 0.35)! : c.divider,
          width: 3,
        ),
      ),
      child: MxIcon(
        icon,
        size: size * 0.42,
        color: earned ? MxFixed.textOnArt : c.textMuted,
      ),
    );
  }
}

class _BadgeSheet extends StatelessWidget {
  const _BadgeSheet({required this.badge, required this.stats});

  final Achievement badge;
  final ReadingStats stats;

  @override
  Widget build(BuildContext context) {
    final c = context.mx;
    final earned = badge.earned(stats);
    final n = badge.progress(stats);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: _Medal(badge: badge, earned: earned, size: 128),
        ),
        const SizedBox(height: 20),
        Text(
          badge.label,
          textAlign: TextAlign.center,
          style: MxText.emptyTitle.copyWith(color: c.text),
        ),
        const SizedBox(height: 6),
        Text(
          badge.how,
          textAlign: TextAlign.center,
          style: MxText.bodyL.copyWith(color: c.textMuted),
        ),
        if (!earned && badge.goal > 1) ...[
          const SizedBox(height: 22),
          MxProgressBar(value: n / badge.goal, fill: c.success, quiz: true),
          const SizedBox(height: 8),
          Text(
            '$n of ${badge.goal}',
            textAlign: TextAlign.center,
            style: MxText.sub.copyWith(color: c.textMuted),
          ),
        ],
        const SizedBox(height: 24),
        SecondaryButton(
          label: earned ? 'Got it' : 'Close',
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }
}
