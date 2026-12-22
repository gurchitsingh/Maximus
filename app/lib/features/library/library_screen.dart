// Library (DESIGN_SPEC 9.2.3, 7.4, 15.3; CONTRACTS 3.2 row order, 19): Your
// study list, Featured hero, Topics for you, one row per topic group, Because you liked X, the people row.
// The people row uses plain posters until Claude Design Prompt 2b (Q2).
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/tokens.dart';
import '../../core/widgets/widgets.dart';
import '../../data/models/catalogue.dart';
import '../../data/models/title.dart';
import '../../data/db/app_database.dart';
import '../../data/providers.dart';
import '../../domain/match/match_scores.dart';
import '../../domain/match/rows.dart';
import '../shared/catalogue_states.dart';
import '../shared/title_visuals.dart';
import 'study_section.dart';

class LibraryScreen extends ConsumerStatefulWidget {
  const LibraryScreen({super.key});

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen> {
  final _forYouKey = GlobalKey();

  void _browse() {
    final ctx = _forYouKey.currentContext;
    if (ctx == null) return;
    Scrollable.ensureVisible(
      ctx,
      duration: MxMotion.reduced(context) ? Duration.zero : MxMotion.fade,
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    final catalogue = ref.watch(catalogueProvider);
    final c = catalogue.value;
    if (c == null) {
      return SafeArea(
        child: catalogue.hasError
            ? CatalogueErrorState(error: catalogue.error)
            : const PosterRowSkeleton(posterWidth: 126),
      );
    }
    if (c.titles.isEmpty) {
      return const SafeArea(child: EmptyCatalogueState());
    }
    final match = ref.watch(matchProvider);
    final studyIds = ref.watch(studyIdsProvider);
    final ratings = ref.watch(ratingsProvider).value ?? const <RatingRow>[];

    final featured = c.title(c.featuredId ?? '');
    // Most recent rating up names the "Because you liked" row (6.3).
    final likedId = ratings.where((r) => r.value == 1).firstOrNull?.titleId;
    final liked = likedId == null ? null : c.title(likedId);
    final people = [
      for (final g in c.groups.where((g) => g.people))
        ...c.titles.where((t) => t.group == g.key),
    ];

    return SafeArea(
      bottom: false,
      child: Column(
        children: [
          const MxTabTopBar(title: 'Library'),
          Expanded(child: _list(c, featured, liked, people, match, studyIds)),
        ],
      ),
    );
  }

  Widget _list(
    Catalogue c,
    TitleSummary? featured,
    TitleSummary? liked,
    List<TitleSummary> people,
    MatchResult match,
    Set<String> studyIds,
  ) {
    PosterItem item(TitleSummary t) => PosterItem(
      id: t.id,
      data: posterData(t, c),
      matchPercent: match.pctOf(t.id),
    );
    void open(String id) => openTitleSheet(context, id);

    return ListView(
      primary: false,
      // Far enough that "Topics for you" is built, so Browse topics can scroll
      // to it even at 200% text on a small phone.
      scrollCacheExtent: const ScrollCacheExtent.pixels(800),
      padding: EdgeInsets.only(bottom: MxNavBar.clearance(context)),
      children: [
        StudySection(catalogue: c, onBrowse: _browse),
        if (featured != null)
          Padding(
            padding: const EdgeInsets.only(top: MxSpace.sectionGap),
            child: HeroBanner(
              art: titleArt(featured, c.image, crop: PosterCrop.hero),
              lines: featured.posterLines,
              brief: featured.brief,
              onTap: () => open(featured.id),
            ),
          ),
        PosterRow(
          key: _forYouKey,
          title: 'Topics for you',
          items: [
            for (final id in forYouIds(match, studyIds)) item(c.title(id)!),
          ],
          onTap: open,
        ),
        for (final g in c.groups.where((g) => !g.people))
          PosterRow(
            title: g.label,
            items: [
              for (final t in c.titles.where((t) => t.group == g.key)) item(t),
            ],
            onTap: open,
          ),
        if (liked != null)
          PosterRow(
            title: 'Because you liked ${liked.name}',
            items: [
              for (final id in becauseYouLikedIds(
                _matchTitles(c),
                liked.id,
                match,
              ))
                item(c.title(id)!),
            ],
            onTap: open,
          ),
        PosterRow(
          title: c.peopleRowLabel,
          items: [for (final t in people) item(t)],
          onTap: open,
        ),
      ],
    );
  }

  static List<MatchTitle> _matchTitles(Catalogue c) => [
    for (final t in c.titles) t.toMatchTitle(),
  ];
}
