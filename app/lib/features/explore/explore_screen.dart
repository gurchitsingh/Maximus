// Explore: search at the top, eras, the question of the day, then every
// topic group and the leaders. Typing swaps the page for the results.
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
import '../meanwhile/meanwhile_tile.dart';
import '../shared/catalogue_states.dart';
import '../shared/title_visuals.dart';
import 'question_of_the_day.dart';
import 'search.dart';

/// The Explore search box, so Home's search button can focus it.
final _searchFocusProvider = Provider<FocusNode>((ref) {
  final node = FocusNode(debugLabel: 'explore-search');
  ref.onDispose(node.dispose);
  return node;
});

/// Goes to Explore with the keyboard up.
void openExploreSearch(BuildContext context, WidgetRef ref) {
  final node = ref.read(_searchFocusProvider);
  context.go(AppRoute.explore.path);
  // The box exists only once the tab has been built.
  WidgetsBinding.instance.addPostFrameCallback((_) {
    if (node.context != null) node.requestFocus();
  });
}

void _openEra(BuildContext context, String group) =>
    context.push(AppRoute.era.location({'group': group}));

class ExploreScreen extends ConsumerStatefulWidget {
  const ExploreScreen({super.key});

  @override
  ConsumerState<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends ConsumerState<ExploreScreen> {
  final _query = TextEditingController();

  @override
  void initState() {
    super.initState();
    _query.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final catalogue = ref.watch(catalogueProvider);
    final c = catalogue.value;
    final Widget body;
    if (c == null) {
      body = catalogue.hasError
          ? CatalogueErrorState(error: catalogue.error)
          : const PosterRowSkeleton(posterWidth: 126);
    } else if (c.titles.isEmpty) {
      body = const EmptyCatalogueState();
    } else if (_query.text.trim().isEmpty) {
      body = _Browse(catalogue: c);
    } else {
      body = _Results(catalogue: c, query: _query.text, onPick: _pick);
    }
    return SafeArea(
      bottom: false,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: _SearchBox(
              controller: _query,
              focusNode: ref.watch(_searchFocusProvider),
            ),
          ),
          Expanded(child: body),
        ],
      ),
    );
  }

  void _pick(String id) {
    FocusScope.of(context).unfocus();
    openTitleSheet(context, id);
  }
}

class _SearchBox extends StatelessWidget {
  const _SearchBox({required this.controller, required this.focusNode});

  final TextEditingController controller;
  final FocusNode focusNode;

  @override
  Widget build(BuildContext context) {
    final c = context.mx;
    final typing = controller.text.isNotEmpty;
    final shape = OutlineInputBorder(
      borderRadius: BorderRadius.circular(28),
      borderSide: BorderSide.none,
    );
    return TextField(
      controller: controller,
      focusNode: focusNode,
      textInputAction: TextInputAction.search,
      style: MxText.input.copyWith(height: 1.3, color: c.text),
      cursorColor: c.accentText,
      decoration: InputDecoration(
        hintText: 'Search topics and people',
        hintStyle: MxText.input.copyWith(height: 1.3, color: c.textMuted),
        filled: true,
        fillColor: c.surface,
        contentPadding: const EdgeInsets.symmetric(vertical: 16),
        prefixIconConstraints: const BoxConstraints(minWidth: 52),
        prefixIcon: Center(
          widthFactor: 1,
          heightFactor: 1,
          child: MxIcon(MxIcons.search, size: 20, color: c.textMuted),
        ),
        suffixIcon: typing
            ? MxIconButton(
                icon: MxIcons.x,
                size: 18,
                label: 'Clear search',
                color: c.textMuted,
                onPressed: controller.clear,
              )
            : null,
        border: shape,
        enabledBorder: shape,
        focusedBorder: shape.copyWith(
          borderSide: BorderSide(color: c.accentOnLight, width: 2),
        ),
      ),
    );
  }
}

class _Browse extends ConsumerWidget {
  const _Browse({required this.catalogue});

  final Catalogue catalogue;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = catalogue;
    // The latest title they liked names a row of its own (6.3).
    final liked = c.title(
      (ref.watch(ratingsProvider).value ?? const <RatingRow>[])
              .where((r) => r.value > 0)
              .firstOrNull
              ?.titleId ??
          '',
    );
    final match = ref.watch(matchProvider);
    PosterItem item(TitleSummary t) =>
        PosterItem(id: t.id, data: posterData(t, c), caption: lessonCount(t));
    List<TitleSummary> of(CatalogueGroup g) => [
      for (final t in c.titles)
        if (t.group == g.key) t,
    ];
    final people = [
      for (final g in c.groups)
        if (g.people) ...of(g),
    ];
    return ListView(
      primary: false,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: EdgeInsets.only(top: 14, bottom: MxNavBar.clearance(context)),
      children: [
        const SectionHeader(title: 'Explore by era'),
        const SizedBox(height: MxSpace.headingToContent),
        _EraTiles(catalogue: c),
        const QuestionOfTheDay(),
        const MeanwhileTile(),
        if (liked != null)
          PosterRow(
            title: 'Because you liked ${liked.name}',
            posterWidth: 137,
            items: [
              for (final id in becauseYouLikedIds(
                [for (final t in c.titles) t.toMatchTitle()],
                liked.id,
                match,
              ))
                item(c.title(id)!),
            ],
            onTap: (id) => openTitleSheet(context, id),
          ),
        for (final g in c.groups)
          if (!g.people)
            PosterRow(
              title: g.label,
              posterWidth: 137,
              items: [for (final t in of(g)) item(t)],
              onTap: (id) => openTitleSheet(context, id),
              onSeeAll: () => _openEra(context, g.key),
            ),
        PosterRow(
          title: c.peopleRowLabel,
          posterWidth: 137,
          items: [for (final t in people) item(t)],
          onTap: (id) => openTitleSheet(context, id),
        ),
      ],
    );
  }
}

/// Topic groups with at least one topic.
List<CatalogueGroup> eraGroups(Catalogue c) => [
  for (final g in c.groups)
    if (!g.people && c.titles.any((t) => t.group == g.key)) g,
];

/// Two rows of tiles, each with a cover leaning out of its corner.
class _EraTiles extends StatelessWidget {
  const _EraTiles({required this.catalogue});

  final Catalogue catalogue;

  @override
  Widget build(BuildContext context) {
    final groups = eraGroups(catalogue);
    Widget tile(CatalogueGroup g) {
      final c = context.mx;
      final first = catalogue.titles.firstWhere((t) => t.group == g.key);
      return SizedBox(
        width: 186,
        height: 96,
        child: MxPressable(
          onPressed: () => _openEra(context, g.key),
          fill: c.surface,
          overlay: c.text.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(MxRadius.resume),
          semanticLabel: g.label,
          child: Stack(
            children: [
              Positioned(
                right: -6,
                bottom: -24,
                child: Transform.rotate(
                  angle: 0.31,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(MxRadius.poster(62)),
                    child: SizedBox(
                      width: 62,
                      height: 93,
                      child: PosterArt(data: posterData(first, catalogue)),
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 14,
                top: 14,
                bottom: 8,
                width: 106,
                child: Text(
                  g.label,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: MxText.segment.copyWith(height: 1.2, color: c.text),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < groups.length; i += 2) ...[
            if (i > 0) const SizedBox(width: 12),
            Column(
              children: [
                tile(groups[i]),
                if (i + 1 < groups.length) ...[
                  const SizedBox(height: 12),
                  tile(groups[i + 1]),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// The same groups as wrapping chips, for Home.
class EraChips extends StatelessWidget {
  const EraChips({super.key, required this.catalogue});

  final Catalogue catalogue;

  @override
  Widget build(BuildContext context) {
    final c = context.mx;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [
          for (final g in eraGroups(catalogue))
            MxPressable(
              onPressed: () => _openEra(context, g.key),
              fill: c.surface,
              overlay: c.text.withValues(alpha: 0.08),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 15,
                ),
                child: Text(
                  g.label,
                  style: MxText.buttonS.copyWith(color: c.text),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Results extends ConsumerWidget {
  const _Results({
    required this.catalogue,
    required this.query,
    required this.onPick,
  });

  final Catalogue catalogue;
  final String query;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.mx;
    final found = searchTitles(catalogue.titles, query);
    final padding = EdgeInsets.only(
      top: 10,
      bottom: MxNavBar.clearance(context),
    );
    if (found.isEmpty) {
      final match = ref.watch(matchProvider);
      return ListView(
        primary: false,
        padding: padding,
        children: [
          const SizedBox(height: 20),
          const Center(child: Max(MaxPose.shrug, height: 170)),
          const SizedBox(height: 14),
          Text(
            'Nothing on “${query.trim()}” yet',
            textAlign: TextAlign.center,
            style: MxText.cardTitle.copyWith(color: c.text),
          ),
          const SizedBox(height: 6),
          Text(
            'Try a place, a person or a war.',
            textAlign: TextAlign.center,
            style: MxText.body.copyWith(color: c.textMuted),
          ),
          PosterRow(
            title: 'Topics for you',
            posterWidth: 137,
            items: [
              for (final id in match.order.take(6))
                if (catalogue.title(id) case final t?)
                  PosterItem(
                    id: t.id,
                    data: posterData(t, catalogue),
                    caption: lessonCount(t),
                  ),
            ],
            onTap: onPick,
          ),
        ],
      );
    }
    return ListView.builder(
      primary: false,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: padding,
      itemCount: found.length,
      itemBuilder: (_, i) =>
          TitleRow(title: found[i], catalogue: catalogue, onTap: onPick),
    );
  }
}

/// One topic as a row: small cover, name, brief. Search and era pages.
class TitleRow extends StatelessWidget {
  const TitleRow({
    super.key,
    required this.title,
    required this.catalogue,
    required this.onTap,
  });

  final TitleSummary title;
  final Catalogue catalogue;
  final ValueChanged<String> onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.mx;
    return Semantics(
      container: true,
      button: true,
      label: '${title.name}, ${lessonCount(title)}',
      excludeSemantics: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: () => onTap(title.id),
          overlayColor: WidgetStatePropertyAll(c.text.withValues(alpha: 0.08)),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(MxRadius.poster(60)),
                  child: SizedBox(
                    width: 60,
                    height: 90,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        PosterArt(data: posterData(title, catalogue)),
                        const BookSpine(),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: MxText.rowTitleL.copyWith(color: c.text),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        title.brief,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: MxText.sub.copyWith(
                          fontWeight: FontWeight.w400,
                          color: c.textMuted,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        lessonCount(title),
                        style: MxText.caption.copyWith(color: c.text),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
