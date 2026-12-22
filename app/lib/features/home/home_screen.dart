// Home (FLOW 3): Continue card, study list progress, Topics for you, Fact of
// the day, On This Day (hidden when there is no data, 11.19), then scores.
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/router.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/widgets.dart';
import '../../data/db/app_database.dart';
import '../../data/providers.dart';
import '../../domain/match/rows.dart';
import '../factday/fact_of_the_day_card.dart';
import '../journey/journey_screen.dart' show journeyProvider;
import '../on_this_day/on_this_day_card.dart';
import '../quiz/quiz_scores.dart';
import '../shared/catalogue_states.dart';
import '../shared/title_visuals.dart';
import 'continue_target.dart';

/// Greeting by local time of day (DESIGN_SPEC 11.19).
String greetingFor(DateTime now) => switch (now.hour) {
  >= 5 && < 12 => 'Good morning',
  >= 12 && < 18 => 'Good afternoon',
  _ => 'Good evening',
};

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SafeArea(
      bottom: false,
      child: Column(
        children: [
          MxTabTopBar(
            title: greetingFor(DateTime.now()),
            // Hidden gallery: long-press the logo (debug builds only).
            leading: GestureDetector(
              onLongPress: kDebugMode
                  ? () => context.push(AppRoute.gallery.path)
                  : null,
              child: const MxLogo(size: 30),
            ),
          ),
          const Expanded(child: _HomeBody()),
        ],
      ),
    );
  }
}

class _HomeBody extends ConsumerWidget {
  const _HomeBody();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final catalogue = ref.watch(catalogueProvider);
    final c = catalogue.value;
    if (c == null) {
      return catalogue.hasError
          ? CatalogueErrorState(error: catalogue.error)
          : const PosterRowSkeleton();
    }
    if (c.titles.isEmpty) return const EmptyCatalogueState();
    // Background refetch of stale study-list titles (CONTRACTS 3.6).
    ref.watch(staleTitlesRefreshProvider);
    final match = ref.watch(matchProvider);
    final studyIds = ref.watch(studyIdsProvider);
    final study = [
      for (final r
          in ref.watch(studyListProvider).value ?? const <StudyItemRow>[])
        if (c.title(r.titleId) != null) c.title(r.titleId)!,
    ];
    final forYou = [for (final id in forYouIds(match, studyIds)) c.title(id)!];

    final hasScores = ref.watch(quizTilesProvider).isNotEmpty;

    // One job per block, top to bottom: what to do now, where you are, what
    // to try next, then the two daily cards. Scores appear once they exist.
    return ListView(
      // Tabs stay alive in an IndexedStack: never share the primary controller.
      primary: false,
      padding: const EdgeInsets.only(bottom: 20),
      children: [
        const _ContinueSlot(),
        if (study.isNotEmpty) ...[
          const SizedBox(height: MxSpace.sectionGap),
          const SectionHeader(title: 'Your study list'),
          const SizedBox(height: MxSpace.headingToContent),
          for (final t in study.take(2))
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: Consumer(
                builder: (context, ref, _) {
                  final p = ref.watch(titleProgressProvider(t.id));
                  return StudyRow(
                    art: titleArt(t, c.image, crop: PosterCrop.square),
                    name: t.name,
                    subtitle: p.label,
                    progress: p.fraction,
                    onTap: t.lessonCount == 0
                        ? null
                        : () => openReader(context, ref, t.id),
                  );
                },
              ),
            ),
        ],
        PosterRow(
          title: 'Topics for you',
          posterWidth: 128,
          items: [
            for (final t in forYou)
              PosterItem(
                id: t.id,
                data: posterData(t, c),
                matchPercent: match.pctOf(t.id),
              ),
          ],
          onTap: (id) => openTitleSheet(context, id),
        ),
        const FactOfTheDayCard(),
        const Padding(
          padding: EdgeInsets.fromLTRB(20, MxSpace.sectionGap, 20, 0),
          child: OnThisDayCard(),
        ),
        if (hasScores) ...[
          const SizedBox(height: MxSpace.sectionGap),
          const SectionHeader(title: 'Your quiz scores'),
          const SizedBox(height: MxSpace.headingToContent),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 20),
            child: QuizScores(),
          ),
        ],
      ],
    );
  }
}

/// The top card: the next journey node of the title being read, or of the
/// best title to start. One tap opens that node.
class _ContinueSlot extends ConsumerWidget {
  const _ContinueSlot();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.watch(catalogueProvider).value;
    if (c == null) return const SizedBox.shrink();
    final rows =
        ref.watch(progressProvider).value ?? const <LessonProgressRow>[];
    final study = ref.watch(studyListProvider).value ?? const <StudyItemRow>[];
    // Opened titles first, then the study list, then the best matches.
    final ids = [
      for (final r in rows) r.titleId,
      for (final r in study) r.titleId,
      ...ref.watch(matchProvider).order,
      for (final t in c.titles) t.id,
    ];
    if (continuePending(ref, ids)) {
      return const Padding(
        key: ValueKey('continue-placeholder'),
        padding: EdgeInsets.fromLTRB(20, 4, 20, 0),
        child: Skeleton(height: 210, radius: MxRadius.resume),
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
          onAction: () => context.go(AppRoute.library.path),
        ),
      );
    }
    final t = c.title(id)!;
    final p = ref.watch(titleProgressProvider(id));
    final next = ref.watch(journeyProvider(id)).value?.next;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
      child: ResumeCard(
        art: titleArt(t, c.image, crop: PosterCrop.square),
        titleName: t.name,
        lessonLine: next == null
            ? 'Your journey'
            : '${next.label}: ${next.description}',
        progressLabel:
            '${p.completed} of ${t.lessonCount} '
            '${t.lessonCount == 1 ? 'lesson' : 'lessons'} read',
        progress: p.fraction,
        onTap: () => openContinue(context, ref, id),
      ),
    );
  }
}
