// Feed card: a rounded card whose picture melts into it, the year large, the
// fact, one button, and the Like / Save / Dislike column.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../../core/widgets/widgets.dart';
import '../../data/models/title.dart';
import '../../data/repositories/feed_repository.dart';
import '../reader/lesson_body.dart' show showImageDetails;
import '../shared/title_visuals.dart';
import 'feed_providers.dart';

/// Behind a fact whose topic has no painting either. Dark in every theme.
const _plainCard = Color(0xFF282828);

class FeedCard extends StatelessWidget {
  const FeedCard({
    super.key,
    required this.entry,
    required this.onGoDeeper,
    required this.onSave,
    required this.onLike,
    required this.onDislike,
  });

  final FeedEntry entry;
  final VoidCallback onGoDeeper;
  final VoidCallback onSave;
  final VoidCallback onLike;
  final VoidCallback onDislike;

  @override
  Widget build(BuildContext context) {
    final t = entry.title;
    final image = entry.image;
    final inset = MediaQuery.paddingOf(context);
    final year = factYear(entry.fact.text);
    return Padding(
      // A card between the status bar and the floating bar.
      padding: EdgeInsets.fromLTRB(12, inset.top + 8, 12, inset.bottom + 10),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(34),
        child: ColoredBox(
          color: _plainCard,
          child: LayoutBuilder(
            builder: (context, box) {
              final art = box.maxHeight * 0.68;
              return Stack(
                children: [
                  Positioned(
                    left: 0,
                    right: 0,
                    top: 0,
                    height: art,
                    child: image == null
                        // No photo of its own: the topic's painting.
                        ? SlowZoom(
                            child: TitleArt(
                              data: ArtData(
                                bg: _plainCard,
                                tint: _plainCard,
                                titleId: t.id,
                                crop: PosterCrop.poster,
                              ),
                            ),
                          )
                        : TitleArt(data: imageArt(t, image)),
                  ),
                  // The picture melts into the card. One past it, so its
                  // edge never shows.
                  Positioned(
                    left: 0,
                    right: 0,
                    top: art * 0.4,
                    height: art * 0.6 + 1,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            _plainCard.withValues(alpha: 0),
                            _plainCard,
                          ],
                          stops: const [0, 0.92],
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 18,
                    left: 16,
                    // Leaves room for the streak at the right.
                    right: 100,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: TopicTag(label: t.name, tint: MxFixed.textOnArt),
                    ),
                  ),
                  Positioned(
                    left: 20,
                    right: 16,
                    bottom: 20,
                    top: box.maxHeight * 0.3,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Flexible(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Expanded(
                                child: Enter(
                                  order: 1,
                                  child: _FactText(
                                    entry.fact.text,
                                    year: year,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              _FeedActions(
                                factId: entry.fact.id,
                                onSave: onSave,
                                onLike: onLike,
                                onDislike: onDislike,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 18),
                        PrimaryButton(
                          label: entry.isTry || entry.lessonId == null
                              ? 'See the topic'
                              : 'Read the lesson',
                          onPressed: onGoDeeper,
                        ),
                        if (image != null) _CardCredit(image: image),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// The first year in a fact ("1969", "508 BCE"), shown large above it. Null
/// when there is none, or when a plain number could be mistaken for one.
String? factYear(String text) {
  final m = RegExp(
    r'\b(\d{1,4} (?:BCE|BC|CE|AD))\b|\b(?:in|In|by|By|of|since|Since) '
    r'(1\d{3}|20\d{2})\b(?! (?:men|people|soldiers|ships|troops|miles|km))',
  ).firstMatch(text);
  return m?.group(1) ?? m?.group(2);
}

/// Scales down instead of clipping at very large system text sizes.
class _FactText extends StatelessWidget {
  const _FactText(this.text, {this.year});
  final String text;
  final String? year;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (_, box) => FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.bottomLeft,
        child: SizedBox(
          width: box.maxWidth,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (year case final y?) ...[
                ExcludeSemantics(
                  child: Text(
                    y,
                    style: MxText.display.copyWith(
                      fontSize: 38,
                      color: MxFixed.ring,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
              ],
              Text(
                text,
                style: MxText.feedFact.copyWith(
                  fontSize: 19,
                  height: 1.42,
                  fontWeight: FontWeight.w500,
                  color: MxFixed.textOnArt,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The image's credit line (CONTRACTS 2.8); tap opens its details.
class _CardCredit extends StatelessWidget {
  const _CardCredit({required this.image});
  final ContentImage image;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Image credit: ${image.creditLine}. Show details.',
      excludeSemantics: true,
      child: InkWell(
        onTap: () => showImageDetails(context, image),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: MxSpace.minTouch),
          child: Align(
            alignment: Alignment.centerLeft,
            widthFactor: 1,
            child: Text(
              image.creditLine,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: MxText.caption.copyWith(
                color: MxFixed.textOnArt.withValues(alpha: 0.85),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FeedActions extends ConsumerWidget {
  const _FeedActions({
    required this.factId,
    required this.onSave,
    required this.onLike,
    required this.onDislike,
  });

  final String factId;
  final VoidCallback onSave;
  final VoidCallback onLike;
  final VoidCallback onDislike;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(feedFactStateProvider(factId));
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        FeedActionButton(
          icon: MxIcons.heart,
          label: 'Like',
          active: s.reaction == 1,
          onPressed: onLike,
        ),
        const SizedBox(height: 12),
        FeedActionButton(
          icon: MxIcons.bookmark,
          label: 'Save',
          active: s.saved,
          onPressed: onSave,
        ),
        const SizedBox(height: 12),
        FeedActionButton(
          icon: MxIcons.thumbsDown,
          label: 'Dislike',
          active: s.reaction == -1,
          onPressed: onDislike,
        ),
      ],
    );
  }
}
