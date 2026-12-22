// The two big pictures on Home: today's hero at the top and the topic of the
// week further down.
import 'package:material_ui/material_ui.dart';

import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../../core/util/colors.dart';
import '../../core/widgets/widgets.dart';
import '../../data/models/catalogue.dart';
import '../../data/models/on_this_day.dart';
import '../../data/models/title.dart';
import '../shared/title_visuals.dart';

/// Full width and behind the status bar. On a day whose event belongs to a
/// topic it tells that event; on other days it offers the best match.
class HomeHero extends StatelessWidget {
  const HomeHero({
    super.key,
    required this.title,
    required this.catalogue,
    required this.onTap,
    this.onThisDay,
  });

  final TitleSummary title;
  final Catalogue catalogue;
  final OnThisDay? onThisDay;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.mx;
    final otd = onThisDay;
    final event = otd?.featured;
    final tag = event == null
        ? 'Picked for you'
        : 'On this day, ${event.year < 0 ? '${-event.year} BCE' : event.year}';
    final heading = event?.text ?? title.name;
    final link = event == null ? 'Start here' : 'Read ${title.name}';
    return Semantics(
      container: true,
      button: true,
      label: '$tag. $heading. $link',
      onTap: onTap,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 420),
          child: Stack(
            alignment: Alignment.bottomLeft,
            children: [
              Positioned.fill(
                child: TitleArt(
                  data: titleArt(
                    title,
                    catalogue.image,
                    crop: PosterCrop.poster,
                  ),
                ),
              ),
              // Fades into the page, so the picture has no bottom edge.
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        c.bg.withValues(alpha: 0),
                        c.bg.withValues(alpha: 0.82),
                        c.bg,
                      ],
                      stops: const [0.42, 0.74, 0.97],
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 190, 48, 14),
                child: ExcludeSemantics(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      DecoratedBox(
                        decoration: const ShapeDecoration(
                          color: MxFixed.feedActionBg,
                          shape: StadiumBorder(),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 7,
                          ),
                          child: Text(
                            tag,
                            style: MxText.sub.copyWith(
                              height: 1.1,
                              color: MxFixed.textOnArt,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        heading,
                        maxLines: 5,
                        overflow: TextOverflow.ellipsis,
                        style:
                            (heading.length > 60
                                    ? MxText.otdTitle
                                    : MxText.screenTitle)
                                .copyWith(height: 1.2, color: c.text),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: Text(
                              link,
                              style: MxText.hint.copyWith(color: c.text),
                            ),
                          ),
                          const SizedBox(width: 6),
                          MxIcon(MxIcons.chevronRight, size: 16, color: c.text),
                        ],
                      ),
                      if (otd != null) ...[
                        const SizedBox(height: 8),
                        // The licence asks for the source beside the text.
                        Text(
                          otd.caption,
                          style: MxText.caption.copyWith(
                            fontWeight: FontWeight.w400,
                            color: c.textMuted,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A band in the topic's own colour: its cover, Marky looking at it, and one
/// line about it.
class TopicOfTheWeek extends StatelessWidget {
  const TopicOfTheWeek({
    super.key,
    required this.title,
    required this.catalogue,
    required this.onTap,
  });

  final TitleSummary title;
  final Catalogue catalogue;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bg = hexColor(title.bg), tint = hexColor(title.tint);
    // Dark enough for white text whatever the topic's colours are.
    Color deep(Color c, double lightness) {
      final h = HSLColor.fromColor(c);
      return h
          .withLightness(lightness)
          .withSaturation(h.saturation.clamp(0.0, 0.7))
          .toColor();
    }

    return Semantics(
      container: true,
      button: true,
      label: 'Topic of the week. ${title.name}. ${title.brief}',
      onTap: onTap,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: ExcludeSemantics(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: const Alignment(0, -0.1),
                radius: 0.9,
                // Mostly the topic's own bg: a yellow or green tint alone
                // turns muddy once it is dark enough for white text.
                colors: [
                  Color.lerp(deep(bg, 0.36), deep(tint, 0.42), 0.28)!,
                  deep(bg, 0.12),
                ],
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 26, 20, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Topic of the week',
                    style: MxText.section.copyWith(color: MxFixed.textOnArt),
                  ),
                  const SizedBox(height: 22),
                  Center(
                    child: SizedBox(
                      width: 316,
                      height: 264,
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Positioned(
                            left: 0,
                            top: 36,
                            child: Transform.rotate(
                              angle: -0.14,
                              child: const Marky(
                                MarkyPose.watching,
                                height: 214,
                              ),
                            ),
                          ),
                          Positioned(
                            left: 104,
                            top: 0,
                            child: PosterCard(
                              data: posterData(title, catalogue),
                              width: 176,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: MxFixed.textOnArt.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(MxRadius.resume),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  title.name,
                                  style: MxText.groupTitle.copyWith(
                                    height: 1.2,
                                    color: MxFixed.textOnArt,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  title.brief,
                                  maxLines: 3,
                                  overflow: TextOverflow.ellipsis,
                                  style: MxText.body.copyWith(
                                    color: MxFixed.textOnArt.withValues(
                                      alpha: 0.82,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          const MxIcon(
                            MxIcons.arrowRight,
                            size: 22,
                            color: MxFixed.textOnArt,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
