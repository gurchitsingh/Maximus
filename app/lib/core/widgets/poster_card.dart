// Poster card, 2:3 (DESIGN_SPEC 7.3). With no art (poster_image_id null,
// CONTRACTS 2.1) it draws a tinted gradient. Shaped like a book cover: a
// spine on the left and the topic name in white at the foot.
import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/tokens.dart';
import '../theme/typography.dart';
import '../util/decode_size.dart';
import '../util/image_cache.dart';
import 'buttons.dart';
import 'match_badge.dart';
import 'poster_image.dart';
import 'title_lettering.dart';

/// What a poster shows. Mirrors the title summary fields it needs.
@immutable
class PosterData {
  const PosterData({
    required this.lines,
    required this.lettering,
    required this.bg,
    required this.tint,
    this.imageUrl,
    this.titleId,
    this.name,
  });

  final List<String> lines;
  final MxLettering lettering;
  final Color bg;
  final Color tint;

  /// Resolved poster image URL, or null for the gradient fallback.
  final String? imageUrl;

  /// Catalogue id; a bundled poster for it replaces the image and gradient.
  final String? titleId;

  /// "Ancient Greece". Null falls back to [lines] in normal case.
  final String? name;

  /// The words printed on the cover.
  String get coverTitle =>
      name ??
      [
        for (final l in lines)
          if (l.trim().isNotEmpty)
            l
                .trim()
                .split(' ')
                .map(
                  (w) => w.length < 2
                      ? w
                      : w[0].toUpperCase() + w.substring(1).toLowerCase(),
                )
                .join(' '),
      ].join('\n');

  String get semanticLabel => lines.where((l) => l.trim().isNotEmpty).join(' ');
}

class PosterCard extends StatelessWidget {
  const PosterCard({
    super.key,
    required this.data,
    this.width = 128,
    this.matchPercent,
    this.compactBadge = false,
    this.onTap,
  });

  final PosterData data;

  /// 128 Home "For you", 126 Library rows, 170 first matches, 112 alt.
  final double width;
  final int? matchPercent;
  final bool compactBadge;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final w = width;
    final radius = BorderRadius.circular(MxRadius.poster(w));
    final card = SizedBox(
      width: w,
      height: w * 1.5,
      child: ClipRRect(
        borderRadius: radius,
        child: Stack(
          fit: StackFit.expand,
          children: [
            PosterArt(data: data),
            // Dusk under the name, so white text reads on day art too.
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.bottomCenter,
                  end: Alignment.topCenter,
                  colors: [
                    MxFixed.scrimA(0.62),
                    MxFixed.scrimA(0.28),
                    MxFixed.scrimA(0),
                  ],
                  stops: const [0, 0.3, 0.55],
                ),
              ),
            ),
            const BookSpine(),
            Positioned(
              left: 0.08 * w,
              right: 0.06 * w,
              bottom: 0.07 * w,
              child: Text(
                data.coverTitle,
                textAlign: TextAlign.center,
                maxLines: 4,
                textScaler: TextScaler.noScaling,
                style: MxText.cardTitle.copyWith(
                  fontSize: w * coverFont(data.coverTitle),
                  fontWeight: FontWeight.w800,
                  height: 1.08,
                  color: MxFixed.textOnArt,
                ),
              ),
            ),
            if (matchPercent != null)
              Positioned(
                top: 8,
                left: 8,
                child: MatchBadge(
                  percent: matchPercent!,
                  posterWidth: w,
                  compact: compactBadge,
                ),
              ),
          ],
        ),
      ),
    );

    final label = matchPercent == null
        ? data.semanticLabel
        : '${data.semanticLabel}, $matchPercent% match';
    // Display-only posters must not take the disabled (0.4 opacity) path.
    if (onTap == null) {
      return Semantics(
        image: true,
        label: label,
        excludeSemantics: true,
        child: card,
      );
    }
    return MxPressable(
      onPressed: onTap,
      borderRadius: radius,
      semanticLabel: label,
      overlay: const Color(0x24000000),
      child: card,
    );
  }
}

/// Cover title size as a share of the cover width: long single words
/// ("Independence") shrink so they never break.
double coverFont(String title) {
  final longest = title
      .split(RegExp(r'\s'))
      .fold<int>(0, (n, w) => w.length > n ? w.length : n);
  return longest <= 8 ? 0.112 : 0.112 * 8 / longest;
}

/// The finished book on a fan of its idea cards.
class IdeaDeck extends StatelessWidget {
  const IdeaDeck({super.key, required this.cover, this.width = 128});

  final PosterData cover;
  final double width;

  @override
  Widget build(BuildContext context) {
    final c = context.mx;
    final w = width;
    const n = 7;
    return ExcludeSemantics(
      child: SizedBox(
        height: w * 1.95,
        width: w * 2.7,
        child: Stack(
          alignment: Alignment.bottomCenter,
          children: [
            for (var i = 0; i < n; i++)
              Positioned(
                bottom: w * 0.72,
                child: Transform.rotate(
                  // Fanned like a hand of cards held below the cover.
                  angle: (i - (n - 1) / 2) * 0.24,
                  alignment: const Alignment(0, 2.4),
                  child: Container(
                    width: w * 0.66,
                    height: w * 0.95,
                    decoration: BoxDecoration(
                      color: c.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: c.accent, width: 3),
                    ),
                  ),
                ),
              ),
            PosterCard(data: cover, width: w),
          ],
        ),
      ),
    );
  }
}

/// The lit left edge that makes a cover read as a book.
class BookSpine extends StatelessWidget {
  const BookSpine({super.key});

  @override
  Widget build(BuildContext context) => const Align(
    alignment: Alignment.centerLeft,
    child: SizedBox(
      width: 7,
      height: double.infinity,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0x38FFFFFF), Color(0x33000000), Color(0x00000000)],
            stops: [0, 0.7, 1],
          ),
        ),
      ),
    ),
  );
}

/// Poster background: bundled poster art (CONTRACTS 21) when the title has
/// one, else network art, else the tinted gradient.
/// Also used for the error fallback of a failed image load.
class PosterArt extends StatelessWidget {
  const PosterArt({super.key, required this.data});

  final PosterData data;

  @override
  Widget build(BuildContext context) {
    final fallback = TintedGradient(bg: data.bg, tint: data.tint);
    return PosterImage(
      titleId: data.titleId,
      fallback: _network(data.imageUrl, fallback),
    );
  }

  static Widget _network(String? url, Widget fallback) {
    if (url == null) return fallback;
    return LayoutBuilder(
      builder: (context, box) {
        final size = DecodeSize.of(box, MediaQuery.devicePixelRatioOf(context));
        return CachedNetworkImage(
          imageUrl: url,
          cacheManager: mxImageCache,
          memCacheWidth: size.width,
          memCacheHeight: size.height,
          fit: BoxFit.cover,
          alignment: Alignment.topCenter, // xMidYMin slice
          placeholder: (_, _) => fallback,
          errorWidget: (_, _, _) => fallback,
          fadeInDuration: MxMotion.fade,
        );
      },
    );
  }
}

/// Flat-art stand-in: topic bg with a soft tint "light source" near the top
/// (the focal circle in the 10.2 art brief) and a deeper base.
class TintedGradient extends StatelessWidget {
  const TintedGradient({super.key, required this.bg, required this.tint});

  final Color bg;
  final Color tint;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: bg,
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color.lerp(bg, tint, 0.28)!,
            bg,
            Color.lerp(bg, Colors.black, 0.35)!,
          ],
          stops: const [0, 0.55, 1],
        ),
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: const Alignment(0, -0.42),
            radius: 0.62,
            colors: [
              tint.withValues(alpha: 0.75),
              tint.withValues(alpha: 0.22),
              tint.withValues(alpha: 0),
            ],
            stops: const [0, 0.45, 1],
          ),
        ),
      ),
    );
  }
}

/// Up to three covers fanned like books in a hand, the first in front.
/// Decoration: the words around it say what they are.
class CoverFan extends StatelessWidget {
  const CoverFan(this.covers, {super.key, this.width = 130});

  final List<PosterData> covers;

  /// Width of the front cover; everything else scales with it.
  final double width;

  @override
  Widget build(BuildContext context) {
    final w = width;
    // Two covers lean on each other; three fan out.
    final offsets = covers.length == 2
        ? [Offset(w * 0.24, 0), Offset(-w * 0.3, w * 0.07)]
        : [Offset.zero, Offset(-w * 0.58, w * 0.1), Offset(w * 0.58, w * 0.1)];
    final angles = covers.length == 2
        ? const [0.07, -0.13]
        : const [0.0, -0.16, 0.16];
    return ExcludeSemantics(
      child: SizedBox(
        height: w * 1.78,
        child: Stack(
          alignment: Alignment.center,
          children: [
            for (var i = covers.length.clamp(0, 3) - 1; i >= 0; i--)
              Transform.translate(
                offset: offsets[i],
                child: Transform.rotate(
                  angle: angles[i],
                  child: PosterCard(
                    data: covers[i],
                    width: i == 0 ? w : w * 0.9,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
