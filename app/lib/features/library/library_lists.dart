// The three Library lists: what is in each, and the page a stack opens.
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
import '../ideas/ideas.dart' show isIdeaId;
import '../explore/explore_screen.dart' show TitleRow;
import '../shared/catalogue_states.dart';
import '../shared/title_visuals.dart';
import 'study_section.dart';

enum LibraryList {
  study('Study list', 'topic', MxIcons.bookmark),
  facts('Saved facts', 'fact', MxIcons.cards),
  finished('Finished', 'topic', MxIcons.trophy);

  const LibraryList(this.label, this.unit, this.icon);

  final String label;
  final String unit;
  final MxIcons icon;

  String countLabel(int n) => n == 1 ? '1 $unit' : '$n ${unit}s';
}

/// Topic ids whose covers stand for a list (newest first, each once) and how
/// many things are in it.
final libraryListProvider =
    Provider.family<({List<String> ids, int count}), LibraryList>((ref, kind) {
      switch (kind) {
        case LibraryList.study:
          final rows =
              ref.watch(studyListProvider).value ?? const <StudyItemRow>[];
          return (ids: [for (final r in rows) r.titleId], count: rows.length);
        case LibraryList.facts:
          final rows = ref.watch(savedFactsProvider);
          return (
            ids: {for (final r in rows) r.titleId}.toList(),
            count: rows.length,
          );
        case LibraryList.finished:
          final opened = {
            for (final r
                in ref.watch(progressProvider).value ??
                    const <LessonProgressRow>[])
              r.titleId,
          };
          final ids = [
            for (final id in opened)
              if (ref.watch(titleProgressProvider(id)).finished) id,
          ];
          return (ids: ids, count: ids.length);
      }
    });

/// Saved feed facts, latest first.
final savedFactsProvider = Provider<List<FeedStateRow>>(
  (ref) => [
    for (final f in ref.watch(feedStateProvider).value ?? const <FeedStateRow>[])
      if (f.saved && !isIdeaId(f.factId)) f,
  ]..sort((a, b) => b.updatedAt.compareTo(a.updatedAt)),
);

class LibraryListScreen extends ConsumerWidget {
  const LibraryListScreen({super.key, required this.kind});

  final LibraryList kind;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final catalogue = ref.watch(catalogueProvider);
    final cat = catalogue.value;
    final (ids: ids, count: count) = ref.watch(libraryListProvider(kind));
    void browse() => context.go(AppRoute.explore.path);

    final Widget body;
    if (cat == null) {
      body = catalogue.hasError
          ? CatalogueErrorState(error: catalogue.error)
          : const PosterRowSkeleton();
    } else if (count == 0) {
      final (title, text) = switch (kind) {
        LibraryList.study => (
          'Your study list is empty',
          'Add a topic and it waits here.',
        ),
        LibraryList.facts => (
          'No saved facts yet',
          'Tap the bookmark on a fact in the feed to keep it.',
        ),
        LibraryList.finished => (
          'Nothing finished yet',
          'Read every lesson of a topic and its book moves here.',
        ),
      };
      body = Center(
        child: SingleChildScrollView(
          child: EmptyState(
            title: title,
            body: text,
            actionLabel: kind == LibraryList.facts
                ? 'Open the feed'
                : 'Browse topics',
            onAction: kind == LibraryList.facts
                ? () => context.go(AppRoute.feed.path)
                : browse,
          ),
        ),
      );
    } else {
      body = ListView(
        padding: EdgeInsets.only(
          top: 8,
          bottom: MediaQuery.paddingOf(context).bottom + 24,
        ),
        children: switch (kind) {
          LibraryList.study => [StudySection(catalogue: cat, onBrowse: browse)],
          LibraryList.facts => [
            for (final f in ref.watch(savedFactsProvider))
              _SavedFact(key: ValueKey(f.factId), row: f, catalogue: cat),
          ],
          LibraryList.finished => [
            for (final id in ids)
              if (cat.title(id) case final t?)
                TitleRow(
                  title: t,
                  catalogue: cat,
                  onTap: (id) => openTitleSheet(context, id),
                ),
          ],
        },
      );
    }
    return Scaffold(
      backgroundColor: context.mx.bg,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            MxPushedTopBar(title: kind.label),
            Expanded(child: body),
          ],
        ),
      ),
    );
  }
}

/// A kept fact: its topic, the words, and the bookmark to let it go.
class _SavedFact extends ConsumerWidget {
  const _SavedFact({super.key, required this.row, required this.catalogue});

  final FeedStateRow row;
  final Catalogue catalogue;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.mx;
    final title = catalogue.title(row.titleId);
    final detail = ref.watch(titleDetailProvider(row.titleId));
    final fact = <FeedFact?>[
      ...?detail.value?.feedFacts,
    ].firstWhere((f) => f?.id == row.factId, orElse: () => null);
    final words =
        fact?.text ??
        (detail.isLoading
            ? 'Loading this fact.'
            : 'Connect to the internet to see this fact again.');
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: BorderRadius.circular(MxRadius.card),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 6, 16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (title != null) ...[
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(MxRadius.poster(44)),
                    child: SizedBox(
                      width: 44,
                      height: 66,
                      child: PosterArt(data: posterData(title, catalogue)),
                    ),
                  ),
                ),
                const SizedBox(width: 14),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 4),
                    Text(
                      title?.name ?? 'No longer available',
                      style: MxText.sub.copyWith(color: c.textMuted),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      words,
                      style: MxText.bodyL.copyWith(
                        color: fact == null ? c.textMuted : c.text,
                      ),
                    ),
                  ],
                ),
              ),
              MxIconButton(
                icon: MxIcons.bookmark,
                label: 'Remove this fact',
                size: 20,
                color: c.accentText,
                onPressed: () => ref
                    .read(databaseProvider)
                    .userStateDao
                    .toggleFactSaved(factId: row.factId, titleId: row.titleId),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
