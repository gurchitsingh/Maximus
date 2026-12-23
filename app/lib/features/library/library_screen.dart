// Library: what is yours. Three stacks of books (study list, saved facts,
// finished topics), then the ideas collected from finished lessons. Finding
// something new is Explore's job.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/router.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../../core/widgets/widgets.dart';
import '../../data/models/catalogue.dart';
import '../../data/providers.dart';
import '../ideas/idea_card.dart';
import '../ideas/ideas.dart';
import '../shared/catalogue_states.dart';
import '../shared/title_visuals.dart';
import 'library_lists.dart';

class LibraryScreen extends ConsumerStatefulWidget {
  const LibraryScreen({super.key});

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen> {
  /// Topic whose ideas are shown; null = all, [_savedOnly] = bookmarked.
  String? _topic;
  bool _list = false;
  bool _byName = false;

  static const _savedOnly = '*saved';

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
    final ideas = ref.watch(ideasProvider);
    final topics = {for (final i in ideas) i.title.id: i.title.name};
    final saved = ref.watch(savedIdeaIdsProvider);
    final savedCount = ideas.where((i) => saved.contains(i.lesson.id)).length;
    final topic =
        topics.containsKey(_topic) || (_topic == _savedOnly && savedCount > 0)
        ? _topic
        : null;
    final shown = [
      for (final i in ideas)
        if (topic == null ||
            i.title.id == topic ||
            (topic == _savedOnly && saved.contains(i.lesson.id)))
          i,
    ];
    if (_byName) {
      shown.sort((a, b) => a.lesson.heading.compareTo(b.lesson.heading));
    }
    return SafeArea(
      bottom: false,
      child: CustomScrollView(
        primary: false,
        slivers: [
          SliverToBoxAdapter(
            child: MxTabTopBar(
              title: 'Library',
              trailing: MxTextButton(
                label: 'My topics',
                onPressed: () => context.push(AppRoute.myTopics.path),
              ),
            ),
          ),
          SliverToBoxAdapter(child: _Stacks(catalogue: c)),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.only(top: 24, bottom: 12),
              child: SectionHeader(
                title: 'Your ideas',
                trailing: ideas.length < 2
                    ? null
                    : Row(
                        mainAxisSize: MainAxisSize.min,
                        spacing: 8,
                        children: [
                          MxTextButton(
                            label: _byName ? 'A to Z' : 'Newest',
                            onPressed: () => setState(() => _byName = !_byName),
                          ),
                          RoundButton(
                            icon: _list ? MxIcons.library : MxIcons.list,
                            label: _list ? 'Show as covers' : 'Show as a list',
                            onPressed: () => setState(() => _list = !_list),
                          ),
                        ],
                      ),
              ),
            ),
          ),
          if (ideas.isEmpty)
            SliverToBoxAdapter(child: _NoIdeas())
          else ...[
            if (topics.length > 1 || savedCount > 0)
              SliverToBoxAdapter(
                child: _Filters(
                  topics: {
                    if (savedCount > 0) _savedOnly: 'Saved',
                    ...topics,
                  },
                  counts: {
                    _savedOnly: savedCount,
                    for (final id in topics.keys)
                      id: ideas.where((i) => i.title.id == id).length,
                  },
                  total: ideas.length,
                  selected: topic,
                  onSelected: (id) => setState(() => _topic = id),
                ),
              ),
            if (_list)
              SliverList.builder(
                itemCount: shown.length,
                itemBuilder: (_, i) => _IdeaRow(idea: shown[i], catalogue: c),
              )
            else
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              sliver: SliverGrid.builder(
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  crossAxisSpacing: 14,
                  mainAxisSpacing: 18,
                  // The cover, then two name lines and the topic.
                  mainAxisExtent:
                      176 + MediaQuery.textScalerOf(context).scale(74),
                ),
                itemCount: shown.length,
                itemBuilder: (_, i) =>
                    _IdeaTile(idea: shown[i], catalogue: c),
              ),
            ),
          ],
          SliverToBoxAdapter(
            child: SizedBox(height: MxNavBar.clearance(context)),
          ),
        ],
      ),
    );
  }
}

class _Stacks extends ConsumerWidget {
  const _Stacks({required this.catalogue});

  final Catalogue catalogue;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 6),
        const SectionHeader(title: 'Your lists'),
        const SizedBox(height: MxSpace.headingToContent),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final kind in LibraryList.values)
                Padding(
                  padding: EdgeInsets.only(
                    right: kind == LibraryList.values.last ? 0 : 14,
                  ),
                  child: _Stack(kind: kind, catalogue: catalogue),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// One list as three books in a tray.
class _Stack extends ConsumerWidget {
  const _Stack({required this.kind, required this.catalogue});

  final LibraryList kind;
  final Catalogue catalogue;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.mx;
    final (ids: ids, count: count) = ref.watch(libraryListProvider(kind));
    final covers = [
      for (final id in ids)
        if (catalogue.title(id) case final t?) posterData(t, catalogue),
    ].take(3).toList();
    final sub = kind.countLabel(count);
    return SizedBox(
      width: 168,
      child: MxPressable(
        onPressed: () =>
            context.push(AppRoute.libraryList.location({'list': kind.name})),
        borderRadius: BorderRadius.circular(MxRadius.emptyArt),
        semanticLabel: '${kind.label}, $sub',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 168,
              height: 158,
              clipBehavior: Clip.antiAlias,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: c.surface,
                borderRadius: BorderRadius.circular(MxRadius.emptyArt),
              ),
              child: covers.isEmpty
                  ? MxIcon(kind.icon, size: 40, color: c.textMuted)
                  : CoverFan(covers, width: 76),
            ),
            // Clear of the pressed shape's round corners, which would clip it.
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 10, 6, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    kind.label,
                    style: MxText.segment.copyWith(height: 1.3, color: c.text),
                  ),
                  Text(
                    sub,
                    style: MxText.sub.copyWith(
                      fontWeight: FontWeight.w400,
                      color: c.textMuted,
                    ),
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

class _NoIdeas extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 20),
    child: Column(
      children: [
        MaxSays(
          MaxPose.search,
          child: Text(
            'Finish a lesson and its big idea lands here.',
            style: MxText.rowTitle.copyWith(
              height: 1.35,
              color: context.mx.text,
            ),
          ),
        ),
        const SizedBox(height: 18),
        PrimaryButton(
          label: 'Browse topics',
          onPressed: () => context.go(AppRoute.explore.path),
        ),
      ],
    ),
  );
}

class _Filters extends StatelessWidget {
  const _Filters({
    required this.topics,
    required this.counts,
    required this.total,
    required this.selected,
    required this.onSelected,
  });

  final Map<String, String> topics;
  final Map<String, int> counts;
  final int total;
  final String? selected;
  final ValueChanged<String?> onSelected;

  @override
  Widget build(BuildContext context) {
    final c = context.mx;
    Widget chip(String? id, String label, int n) {
      final on = id == selected;
      return Padding(
        padding: const EdgeInsets.only(right: 8),
        child: MxPressable(
          onPressed: () => onSelected(id),
          selected: on,
          semanticLabel: '$label, $n',
          fill: on ? c.accent : c.surface,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
            child: Text(
              '$label  $n',
              style: MxText.chip.copyWith(color: on ? c.onAccent : c.text),
            ),
          ),
        ),
      );
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(20, 0, 12, 16),
      child: Row(
        children: [
          chip(null, 'All', total),
          for (final e in topics.entries) chip(e.key, e.value, counts[e.key]!),
        ],
      ),
    );
  }
}

void _openIdea(BuildContext context, Idea idea) => showMxBottomSheet<void>(
  context: context,
  useRootNavigator: true,
  builder: (_) => IdeaSheet(
    idea: idea,
    onRead: () => context.push(
      AppRoute.reader.location({
        'titleId': idea.title.id,
        'lessonId': idea.lesson.id,
      }),
    ),
  ),
);

/// An idea as a row: its words next to a small cover.
class _IdeaRow extends StatelessWidget {
  const _IdeaRow({required this.idea, required this.catalogue});

  final Idea idea;
  final Catalogue catalogue;

  @override
  Widget build(BuildContext context) {
    final c = context.mx;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
      child: MxPressable(
        borderRadius: BorderRadius.circular(MxRadius.resume),
        fill: c.surface,
        overlay: c.text.withValues(alpha: 0.08),
        semanticLabel: 'Idea: ${idea.lesson.heading}, ${idea.title.name}',
        onPressed: () => _openIdea(context, idea),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(MxRadius.poster(44)),
                child: SizedBox(
                  width: 44,
                  height: 66,
                  child: PosterArt(data: posterData(idea.title, catalogue)),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      idea.lesson.heading,
                      style: MxText.rowTitle.copyWith(
                        height: 1.3,
                        color: c.text,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      idea.title.name,
                      style: MxText.sub.copyWith(
                        fontWeight: FontWeight.w400,
                        color: c.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _IdeaTile extends StatelessWidget {
  const _IdeaTile({required this.idea, required this.catalogue});

  final Idea idea;
  final Catalogue catalogue;

  @override
  Widget build(BuildContext context) {
    final c = context.mx;
    return MxPressable(
      borderRadius: BorderRadius.circular(MxRadius.emptyArt),
      semanticLabel: 'Idea: ${idea.lesson.heading}, ${idea.title.name}',
      onPressed: () => _openIdea(context, idea),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 164,
            width: double.infinity,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: c.surface,
              borderRadius: BorderRadius.circular(MxRadius.emptyArt),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(MxRadius.poster(84)),
              child: SizedBox(
                width: 84,
                height: 126,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    PosterArt(data: posterData(idea.title, catalogue)),
                    const BookSpine(),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            idea.lesson.heading,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: MxText.hint.copyWith(height: 1.25, color: c.text),
          ),
          const SizedBox(height: 2),
          Text(
            idea.title.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: MxText.sub.copyWith(
              fontWeight: FontWeight.w400,
              color: c.textMuted,
            ),
          ),
        ],
      ),
    );
  }
}
