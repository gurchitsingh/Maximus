// Home: a full-width picture for today, then one job per block going down:
// go on reading, what to try next, today's fact, the topic of the week, and
// ways into the rest of the library. The bar on top floats over the picture.
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/router.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../../core/widgets/widgets.dart';
import '../../data/db/app_database.dart';
import '../../data/models/catalogue.dart';
import '../../data/models/title.dart';
import '../../data/providers.dart';
import '../../domain/match/rows.dart';
import '../auth/auth_controller.dart' show currentUserProvider;
import '../explore/explore_screen.dart' show EraChips, openExploreSearch;
import '../factday/fact_of_the_day_card.dart';
import '../journey/journey_screen.dart' show journeyProvider;
import '../leaders/leaders_row.dart';
import '../on_this_day/on_this_day_card.dart';
import '../shared/catalogue_states.dart';
import '../shared/title_visuals.dart';
import '../streak/streak.dart';
import '../weekly/today_section.dart';
import 'continue_target.dart';
import 'home_hero.dart';

/// Greeting by local time of day (DESIGN_SPEC 11.19).
String greetingFor(DateTime now) => switch (now.hour) {
  >= 5 && < 12 => 'Good morning',
  >= 12 && < 18 => 'Good afternoon',
  _ => 'Good evening',
};

/// "Good evening, Gurchit": the first name only, when there is one.
String greetingLine(DateTime now, String? displayName) {
  final first = (displayName ?? '').trim().split(RegExp(r'\s+')).first;
  return first.isEmpty ? greetingFor(now) : '${greetingFor(now)}, $first';
}

/// What Continue can point at: opened titles first, then the study list,
/// then the best matches.
List<String> _continueIds(WidgetRef ref, Catalogue c) => [
  for (final r
      in ref.watch(progressProvider).value ?? const <LessonProgressRow>[])
    r.titleId,
  for (final r in ref.watch(studyListProvider).value ?? const <StudyItemRow>[])
    r.titleId,
  ...ref.watch(matchProvider).order,
  for (final t in c.titles) t.id,
];

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final catalogue = ref.watch(catalogueProvider);
    final c = catalogue.value;
    if (c != null && c.titles.isNotEmpty) {
      return Stack(
        children: [
          _HomeBody(catalogue: c),
          const Positioned(left: 0, right: 0, top: 0, child: _HomeBar()),
        ],
      );
    }
    return SafeArea(
      bottom: false,
      child: Column(
        children: [
          const _HomeBar(padTop: false),
          Expanded(
            child: c != null
                ? const EmptyCatalogueState()
                : catalogue.hasError
                ? CatalogueErrorState(error: catalogue.error)
                : const PosterRowSkeleton(),
          ),
        ],
      ),
    );
  }
}

/// Logo on the left; streak and search in one pill on the right.
class _HomeBar extends ConsumerWidget {
  const _HomeBar({this.padTop = true});

  final bool padTop;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.mx;
    final cat = ref.watch(catalogueProvider).value;
    final next = cat == null
        ? null
        : continueTitleId(ref, _continueIds(ref, cat));
    Widget pill(Widget child) => DecoratedBox(
      decoration: ShapeDecoration(
        color: c.bg.withValues(alpha: 0.86),
        shape: const StadiumBorder(),
      ),
      child: child,
    );
    return SafeArea(
      top: padTop,
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
        child: Row(
          children: [
            // Hidden gallery: long-press the logo (debug builds only).
            GestureDetector(
              onLongPress: kDebugMode
                  ? () => context.push(AppRoute.gallery.path)
                  : null,
              child: pill(
                Padding(
                  padding: const EdgeInsets.fromLTRB(9, 9, 16, 9),
                  child: Row(
                    children: [
                      const MxLogo(size: 30),
                      const SizedBox(width: 9),
                      ExcludeSemantics(
                        child: Text(
                          kAppName,
                          textScaler: TextScaler.noScaling,
                          style: MxText.groupTitle.copyWith(color: c.text),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const Spacer(),
            pill(
              Row(
                children: [
                  StreakButton(
                    onStart: next == null
                        ? () => context.go(AppRoute.explore.path)
                        : () => openContinue(context, ref, next),
                  ),
                  MxIconButton(
                    icon: MxIcons.search,
                    label: 'Search',
                    size: 22,
                    onPressed: () => openExploreSearch(context, ref),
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

/// A new topic every Monday, in catalogue order, the same for everyone.
@visibleForTesting
TitleSummary? topicOfTheWeek(List<TitleSummary> titles, DateTime day) {
  final topics = [
    for (final t in titles)
      if (t.kind == 'topic') t,
  ]..sort((a, b) => a.id.compareTo(b.id));
  if (topics.isEmpty) return null;
  // 1 January 2024 was a Monday. UTC, so a clock change never moves the day.
  final days = DateTime.utc(
    day.year,
    day.month,
    day.day,
  ).difference(DateTime.utc(2024)).inDays;
  return topics[(days / 7).floor() % topics.length];
}

class _HomeBody extends ConsumerWidget {
  const _HomeBody({required this.catalogue});

  final Catalogue catalogue;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = catalogue;
    // Background refetch of stale study-list titles (CONTRACTS 3.6).
    ref.watch(staleTitlesRefreshProvider);
    final match = ref.watch(matchProvider);
    final studyIds = ref.watch(studyIdsProvider);
    final forYou = [for (final id in forYouIds(match, studyIds)) c.title(id)!];
    final now = ref.watch(nowProvider);
    final day = DateTime(now.year, now.month, now.day);
    final otd = ref.watch(onThisDayProvider(day)).value;
    final otdTitle = c.title(otd?.featured.linkedTitleId ?? '');
    final hero = otdTitle ?? forYou.firstOrNull ?? c.titles.first;
    final weekly = topicOfTheWeek(c.titles, day);
    // No picks, likes or lessons yet: nothing is "for you" so far.
    final knownTaste = forYou.any((t) => match.pctOf(t.id) != null);

    // The two topic groups the person's matches fall in most.
    final groups = <String, int>{};
    for (final id in match.order.take(8)) {
      final g = c.title(id)?.group;
      if (g != null) groups[g] = (groups[g] ?? 0) + 1;
    }
    final rows =
        [
          for (final g in c.groups)
            if (!g.people && (groups[g.key] ?? 0) > 0) g,
        ]..sort(
          (a, b) => groups[b.key] != groups[a.key]
              ? groups[b.key]!.compareTo(groups[a.key]!)
              : a.order.compareTo(b.order),
        );

    void open(String id) => openTitleSheet(context, id);
    PosterItem item(TitleSummary t) =>
        PosterItem(id: t.id, data: posterData(t, c), caption: lessonCount(t));

    return ListView(
      // Tabs stay alive in an IndexedStack: never share the primary controller.
      primary: false,
      padding: EdgeInsets.only(bottom: MxNavBar.clearance(context)),
      children: [
        HomeHero(
          title: hero,
          catalogue: c,
          onThisDay: otdTitle == null ? null : otd,
          picked: match.pctOf(hero.id) != null,
          onTap: () => open(hero.id),
        ),
        Enter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
            child: Text(
              greetingLine(now, ref.watch(currentUserProvider)?.displayName),
              style: MxText.body.copyWith(color: context.mx.textMuted),
            ),
          ),
        ),
        Enter(order: 1, child: _ContinueSlot(catalogue: c)),
        // Each hides itself when it has nothing to show.
        const TodaySection(),
        const LeadersRow(),
        Enter(
          order: 2,
          child: PosterRow(
          title: knownTaste ? 'Topics for you' : 'Topics to start with',
          posterWidth: 137,
          items: [for (final t in forYou) item(t)],
            onTap: open,
            onSeeAll: () => context.go(AppRoute.explore.path),
          ),
        ),
        const FactOfTheDayCard(),
        // A date no topic covers still gets its card, just not the picture.
        if (otd != null && otdTitle == null)
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 14, 20, 0),
            child: OnThisDayCard(),
          ),
        if (weekly != null)
          Padding(
            padding: const EdgeInsets.only(top: 34),
            child: TopicOfTheWeek(
              title: weekly,
              catalogue: c,
              onTap: () => open(weekly.id),
            ),
          ),
        const SizedBox(height: 30),
        const SectionHeader(title: 'Explore by era'),
        const SizedBox(height: MxSpace.headingToContent),
        EraChips(catalogue: c),
        for (final g in rows.take(2))
          PosterRow(
            title: g.label,
            posterWidth: 137,
            items: [
              for (final t in c.titles)
                if (t.group == g.key) item(t),
            ],
            onTap: open,
            onSeeAll: () =>
                context.push(AppRoute.era.location({'group': g.key})),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 38, 20, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Still curious?',
                textAlign: TextAlign.center,
                style: MxText.cardTitle.copyWith(color: context.mx.text),
              ),
              const SizedBox(height: 6),
              Text(
                'There are ${c.titles.length} topics to walk through.',
                textAlign: TextAlign.center,
                style: MxText.body.copyWith(color: context.mx.textMuted),
              ),
              const SizedBox(height: 18),
              PrimaryButton(
                label: 'Explore all topics',
                onPressed: () => context.go(AppRoute.explore.path),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// The next journey step of the title being read (or the best one to start),
/// then the other titles in progress, side by side.
class _ContinueSlot extends ConsumerWidget {
  const _ContinueSlot({required this.catalogue});

  final Catalogue catalogue;

  static const _most = 5;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = catalogue;
    final ids = _continueIds(ref, c);
    const header = Padding(
      padding: EdgeInsets.only(top: 30, bottom: MxSpace.headingToContent),
      child: SectionHeader(title: 'Continue'),
    );
    if (continuePending(ref, ids)) {
      return const Column(
        key: ValueKey('continue-placeholder'),
        children: [
          header,
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 20),
            child: Skeleton(height: 152, radius: MxRadius.emptyArt),
          ),
        ],
      );
    }
    final id = continueTitleId(ref, ids);
    if (id == null) {
      return Padding(
        padding: const EdgeInsets.only(top: 24),
        child: EmptyState(
          title: 'You are all caught up',
          body: 'Pick a topic to read again.',
          actionLabel: 'Browse topics',
          onAction: () => context.go(AppRoute.explore.path),
        ),
      );
    }
    final others = {
      for (final r
          in ref.watch(progressProvider).value ?? const <LessonProgressRow>[])
        if (r.titleId != id &&
            c.title(r.titleId) != null &&
            !ref.watch(titleProgressProvider(r.titleId)).finished)
          r.titleId,
    }.take(_most - 1);
    final cards = [
      for (final x in [id, ...others]) _ContinueCard(title: c.title(x)!, catalogue: c),
    ];
    return Column(
      children: [
        header,
        if (cards.length == 1)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: cards.single,
          )
        else
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final (i, card) in cards.indexed) ...[
                  if (i > 0) const SizedBox(width: 12),
                  SizedBox(
                    width: MediaQuery.sizeOf(context).width - 72,
                    child: card,
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

class _ContinueCard extends ConsumerWidget {
  const _ContinueCard({required this.title, required this.catalogue});

  final TitleSummary title;
  final Catalogue catalogue;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = title;
    final p = ref.watch(titleProgressProvider(t.id));
    final next = ref.watch(journeyProvider(t.id)).value?.next;
    return ResumeCard(
      art: titleArt(t, catalogue.image, crop: PosterCrop.poster),
      titleName: t.name,
      lessonLine: next == null
          ? 'Your journey'
          : '${next.label}: ${next.description}',
      progressLabel:
          '${p.completed} of ${t.lessonCount} '
          '${t.lessonCount == 1 ? 'lesson' : 'lessons'} read',
      progress: p.fraction,
      onTap: () => openContinue(context, ref, t.id),
    );
  }
}
