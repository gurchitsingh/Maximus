// The same year in other places (docs/LEADERS_CONTRACT.md, pictures 14, 15).
// Arrows or a swipe change the year; a card opens its lesson in the reader.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/router.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../../core/widgets/widgets.dart';
import '../../data/models/meanwhile.dart';
import '../../data/providers.dart';
import '../../data/repositories/story_repository.dart';
import '../shared/story_image.dart';
import '../shared/title_visuals.dart';
import 'meanwhile_words.dart';

class MeanwhileScreen extends ConsumerWidget {
  const MeanwhileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            const MxPushedTopBar(title: 'Meanwhile in the world'),
            Expanded(
              child: ref
                  .watch(meanwhileProvider)
                  .when(
                    skipLoadingOnRefresh: false,
                    loading: () => const LoadingState(),
                    error: (_, _) => ErrorState(
                      onRetry: () => ref.invalidate(meanwhileProvider),
                    ),
                    data: (years) => years.isEmpty
                        ? const EmptyState(
                            title: 'Nothing here yet',
                            body: 'Years from around the world are on the way.',
                          )
                        : _Years(years),
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Years extends StatefulWidget {
  const _Years(this.years);

  final List<MeanwhileYear> years;

  @override
  State<_Years> createState() => _YearsState();
}

class _YearsState extends State<_Years> {
  late int _at = featuredIndex(widget.years);
  late final _pages = PageController(initialPage: _at);

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _go(int i) {
    if (MxMotion.reduced(context)) {
      _pages.jumpToPage(i);
    } else {
      _pages.animateToPage(
        i,
        duration: MxMotion.pageIn,
        curve: Curves.easeOutCubic,
      );
    }
  }

  Widget _arrow(MxIcons icon, String label, int to) {
    final can = to >= 0 && to < widget.years.length;
    return Opacity(
      opacity: can ? 1 : 0.35,
      child: RoundButton(
        icon: icon,
        label: label,
        onPressed: can ? () => _go(to) : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final label = yearLabel(widget.years[_at].year);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 10),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: 22,
            children: [
              _arrow(MxIcons.chevronLeft, 'Earlier year', _at - 1),
              Flexible(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: 150),
                  child: Semantics(
                    header: true,
                    liveRegion: true,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        label,
                        style: MxText.scoreXL.copyWith(
                          fontSize: 52,
                          color: context.mx.accentText,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              _arrow(MxIcons.chevronRight, 'Later year', _at + 1),
            ],
          ),
        ),
        Expanded(
          child: PageView.builder(
            controller: _pages,
            itemCount: widget.years.length,
            onPageChanged: (i) => setState(() => _at = i),
            itemBuilder: (context, i) => ListView(
              primary: false,
              padding: EdgeInsets.fromLTRB(
                20,
                8,
                20,
                30 + MediaQuery.paddingOf(context).bottom,
              ),
              children: [
                for (final (n, p) in widget.years[i].places.indexed) ...[
                  if (n > 0) const SizedBox(height: 14),
                  Enter(order: n, child: _PlaceCard(p)),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _PlaceCard extends ConsumerWidget {
  const _PlaceCard(this.place);

  final MeanwhilePlace place;

  /// The reader goes by lesson id; the data gives the lesson's number.
  Future<void> _open(BuildContext context, WidgetRef ref) async {
    final at = place.lesson!;
    final router = GoRouter.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final detail = titleDetailProvider(at.titleId);
    // Held so the title is not dropped while it loads.
    final held = ref.listenManual(detail, (_, _) {});
    try {
      final title = await ref.read(detail.future);
      final lesson = title.lessons.firstWhere((l) => l.index == at.index);
      if (!context.mounted) return;
      router.push(
        AppRoute.reader.location({
          'titleId': at.titleId,
          'lessonId': lesson.id,
        }),
      );
    } catch (_) {
      // A failed load is tried afresh on the next tap.
      ref.invalidate(detail);
      messenger.showSnackBar(
        const SnackBar(content: Text('Could not open the lesson. Try again.')),
      );
    } finally {
      held.close();
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final open = place.lesson == null ? null : () => _open(context, ref);
    // A topic cover stands for the whole topic, not for this year, so it
    // never fills a card.
    if (place.image.startsWith('topic:')) {
      return _CalmCard(place, onOpen: open);
    }
    return MxPressable(
      borderRadius: BorderRadius.circular(MxRadius.sheet),
      fill: context.mx.surface,
      semanticLabel: '${place.place}. ${place.text} Open the lesson.',
      onPressed: open,
      child: ExcludeSemantics(
        child: Stack(
          children: [
            Positioned.fill(child: StoryImage(place.image)),
            const Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: [0.34, 1],
                    colors: [Colors.transparent, Color(0xD6000000)],
                  ),
                ),
              ),
            ),
            // Grows past 296 when large text needs it.
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 296),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    DecoratedBox(
                      decoration: const ShapeDecoration(
                        color: Color(0x8C000000),
                        shape: StadiumBorder(),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        child: Text(
                          place.place,
                          style: MxText.hint.copyWith(color: MxFixed.textOnArt),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(4, 40, 4, 0),
                      child: Text(
                        place.text,
                        style: MxText.otdTitle.copyWith(
                          height: 1.3,
                          color: MxFixed.textOnArt,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A place with no picture of the event: the words large, and the topic's small
/// cover with its name as the way to read more.
class _CalmCard extends ConsumerWidget {
  const _CalmCard(this.place, {required this.onOpen});

  final MeanwhilePlace place;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.mx;
    final catalogue = ref.watch(catalogueProvider).value;
    final title = catalogue?.title(place.image.substring('topic:'.length));
    return MxPressable(
      borderRadius: BorderRadius.circular(MxRadius.sheet),
      fill: c.surface,
      semanticLabel: [
        '${place.place}. ${place.text}',
        if (onOpen != null)
          'Read more${title == null ? '' : ' in ${title.name}'}.',
      ].join(' '),
      onPressed: onOpen,
      child: ExcludeSemantics(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: DecoratedBox(
                  decoration: ShapeDecoration(
                    color: c.surfaceRaised,
                    shape: const StadiumBorder(),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    child: Text(
                      place.place,
                      style: MxText.hint.copyWith(color: c.text),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 20, 4, 22),
                child: Text(
                  place.text,
                  style: MxText.feedFact.copyWith(color: c.text),
                ),
              ),
              Divider(height: 1, color: c.divider),
              const SizedBox(height: 14),
              Row(
                children: [
                  if (catalogue != null && title != null) ...[
                    ClipRRect(
                      borderRadius: BorderRadius.circular(MxRadius.poster(44)),
                      child: SizedBox(
                        width: 44,
                        height: 66,
                        child: TitleArt(
                          data: titleArt(
                            title,
                            catalogue.image,
                            crop: PosterCrop.poster,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (title != null)
                          Text(
                            title.name,
                            style: MxText.rowTitle.copyWith(color: c.text),
                          ),
                        if (onOpen != null) ...[
                          const SizedBox(height: 4),
                          Text(
                            'Read more',
                            style: MxText.hint.copyWith(color: c.accentText),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
