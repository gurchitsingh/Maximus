// Title surfaces for Home, Library and Study: hero banner (DESIGN_SPEC 7.4),
// Continue card, study rows (7.6) and the poster row (7.3, 3).
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/tokens.dart';
import '../theme/typography.dart';
import 'buttons.dart';
import 'mx_icon.dart';
import 'poster_card.dart';
import 'progress_bars.dart';
import 'section_header.dart';
import 'title_art.dart';

/// Library "Featured": full width, h380, 4:3 art at the top (so the whole
/// subject shows, not a zoomed corner), scrim, title + Start.
class HeroBanner extends StatelessWidget {
  const HeroBanner({
    super.key,
    required this.art,
    required this.lines,
    required this.brief,
    required this.onTap,
    this.onStart,
    this.startLabel = 'Start',
  });

  final ArtData art;
  final List<String> lines;
  final String brief;
  final VoidCallback onTap;

  /// Null hides the button: the banner itself still opens the title sheet.
  final VoidCallback? onStart;
  final String startLabel;

  static const _height = 380.0;

  static const _shadow = [
    Shadow(color: MxFixed.heroShadow, offset: Offset(0, 3)),
  ];

  @override
  Widget build(BuildContext context) {
    final name = lines.where((l) => l.trim().isNotEmpty).join(' ');
    return Semantics(
      button: true,
      label: 'Featured: $name',
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          height: _height,
          child: Stack(
            fit: StackFit.expand,
            children: [
              ColoredBox(color: art.bg),
              LayoutBuilder(
                builder: (context, box) => Align(
                  alignment: Alignment.topCenter,
                  child: SizedBox(
                    width: box.maxWidth,
                    height: math.min(box.maxWidth * 0.75, _height),
                    child: TitleArt(data: art),
                  ),
                ),
              ),
              // Opaque past the art's lower edge, so no seam shows.
              const ArtScrim(alpha: 0.96, from: 0.23, to: 0.55),
              Positioned(
                left: 20,
                right: 20,
                bottom: 20,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ExcludeSemantics(
                      child: Text(
                        'FEATURED',
                        style: MxText.kicker.copyWith(
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 15 * 0.34,
                          color: MxFixed.heroTitle,
                          shadows: const [
                            Shadow(
                              color: MxFixed.heroShadow,
                              offset: Offset(0, 2),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    for (final l in lines)
                      if (l.trim().isNotEmpty)
                        Text(
                          l.toUpperCase(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textScaler: TextScaler.noScaling,
                          style: MxText.heroTitle.copyWith(
                            color: MxFixed.heroTitle,
                            shadows: _shadow,
                          ),
                        ),
                    const SizedBox(height: 10),
                    Text(
                      brief,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: MxText.body.copyWith(
                        height: 1.4,
                        color: MxFixed.textOnArt,
                      ),
                    ),
                    if (onStart != null) ...[
                      const SizedBox(height: 14),
                      PillCta(
                        label: startLabel,
                        tint: art.tint,
                        onPressed: onStart,
                      ),
                    ],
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

/// Home "Continue" card: small cover, name, progress and what comes next.
class ResumeCard extends StatelessWidget {
  const ResumeCard({
    super.key,
    required this.art,
    required this.titleName,
    required this.lessonLine,
    required this.progressLabel,
    required this.progress,
    required this.onTap,
  });

  final ArtData art;
  final String titleName;

  /// "3 of 8 lessons read".
  final String progressLabel;

  /// "Lesson 4: Why the Republic fell".
  final String lessonLine;
  final double progress;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.mx;
    return MxPressable(
      onPressed: onTap,
      fill: c.surface,
      overlay: c.text.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(MxRadius.emptyArt),
      semanticLabel: 'Continue $titleName. $lessonLine. $progressLabel',
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(MxRadius.poster(80)),
              child: SizedBox(
                width: 80,
                height: 120,
                child: Stack(
                  fit: StackFit.expand,
                  children: [TitleArt(data: art), const BookSpine()],
                ),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    titleName,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: MxText.groupTitle.copyWith(
                      height: 1.2,
                      color: c.text,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    progressLabel,
                    style: MxText.sub.copyWith(
                      fontWeight: FontWeight.w400,
                      color: c.textMuted,
                    ),
                  ),
                  const SizedBox(height: 10),
                  MxProgressBar(value: progress, fill: c.success, quiz: true),
                  const SizedBox(height: 12),
                  Text(
                    lessonLine,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: MxText.hint.copyWith(color: c.text),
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

/// Study row. [card] = Study tab variant (surface card, name 17, remove X);
/// otherwise the Home variant (no card).
class StudyRow extends StatelessWidget {
  const StudyRow({
    super.key,
    required this.art,
    required this.name,
    required this.subtitle,
    required this.progress,
    required this.onTap,
    this.card = false,
    this.onRemove,
  });

  final ArtData art;
  final String name;

  /// "Lesson 4 of 8" or "Not started".
  final String subtitle;
  final double progress;
  final VoidCallback? onTap;
  final bool card;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final c = context.mx;
    final body = Row(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(MxRadius.thumb),
          child: SizedBox.square(dimension: 64, child: TitleArt(data: art)),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: (card ? MxText.rowTitleL : MxText.rowTitle).copyWith(
                  color: c.text,
                ),
              ),
              const SizedBox(height: 2),
              Text(subtitle, style: MxText.sub.copyWith(color: c.textMuted)),
              const SizedBox(height: 8),
              MxProgressBar(value: progress, fill: art.tint),
            ],
          ),
        ),
        if (onRemove != null) ...[
          const SizedBox(width: 4),
          MxIconButton(
            icon: MxIcons.x,
            size: 20,
            color: c.textMuted,
            label: 'Remove $name',
            onPressed: onRemove,
          ),
        ],
      ],
    );
    final radius = BorderRadius.circular(card ? MxRadius.card : MxRadius.thumb);
    final content = card
        ? Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: c.surface,
              borderRadius: radius,
              border: Border.all(color: c.divider),
            ),
            child: body,
          )
        : body;
    return Semantics(
      container: true,
      button: onTap != null,
      label: '$name, $subtitle',
      onTap: onTap,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          overlayColor: WidgetStatePropertyAll(c.text.withValues(alpha: 0.08)),
          child: content,
        ),
      ),
    );
  }
}

/// One poster item of a row.
@immutable
class PosterItem {
  const PosterItem({
    required this.id,
    required this.data,
    this.matchPercent,
    this.caption,
  });

  final String id;
  final PosterData data;
  final int? matchPercent;

  /// Under the cover, below the name: "12 lessons".
  final String? caption;
}

/// Section heading + horizontal poster row (gap 12, 20 side padding, edge
/// to edge). Hidden when empty (CONTRACTS 3.2 "rows with no titles").
class PosterRow extends StatelessWidget {
  const PosterRow({
    super.key,
    required this.title,
    required this.items,
    required this.onTap,
    this.posterWidth = 126,
    this.onSeeAll,
  });

  final String title;

  /// "See all" beside the heading.
  final VoidCallback? onSeeAll;
  final List<PosterItem> items;
  final ValueChanged<String> onTap;
  final double posterWidth;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: MxSpace.sectionGap),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeader(
            title: title,
            trailing: onSeeAll == null
                ? null
                : MxTextButton(
                    label: 'See all',
                    style: MxTextButtonStyle.plain,
                    onPressed: onSeeAll,
                  ),
          ),
          SizedBox(height: onSeeAll == null ? MxSpace.headingToContent : 4),
          SizedBox(
            // Cover, then two name lines and the caption at any text size.
            height:
                posterWidth * 1.5 +
                (items.any((i) => i.caption != null)
                    ? 14 + MediaQuery.textScalerOf(context).scale(58)
                    : 0),
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: MxSpace.gutter),
              itemCount: items.length,
              separatorBuilder: (_, _) =>
                  const SizedBox(width: MxSpace.posterRowGap),
              itemBuilder: (_, i) => _PosterTile(
                key: ValueKey(items[i].id),
                item: items[i],
                width: posterWidth,
                onTap: () => onTap(items[i].id),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A cover with its name and lesson count under it.
class _PosterTile extends StatelessWidget {
  const _PosterTile({
    super.key,
    required this.item,
    required this.width,
    required this.onTap,
  });

  final PosterItem item;
  final double width;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final card = PosterCard(
      data: item.data,
      width: width,
      matchPercent: item.matchPercent,
      onTap: onTap,
    );
    final caption = item.caption;
    if (caption == null) return Align(alignment: Alignment.topLeft, child: card);
    final c = context.mx;
    return SizedBox(
      width: width,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          card,
          const SizedBox(height: 10),
          // The cover is the button and already says the name.
          ExcludeSemantics(
            child: GestureDetector(
              onTap: onTap,
              behavior: HitTestBehavior.opaque,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.data.coverTitle.replaceAll('\n', ' '),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: MxText.hint.copyWith(
                      height: 1.25,
                      color: c.text,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    caption,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: MxText.sub.copyWith(
                      fontWeight: FontWeight.w400,
                      color: c.textMuted,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
