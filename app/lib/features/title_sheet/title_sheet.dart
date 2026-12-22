// Topic sheet: the picture with the name on it, match and length on one
// line, Start, study list, then Love it, Like it or Dislike. Leaders and
// thinkers get the same sheet until S5 builds the person sheet (12.5).
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../../core/util/colors.dart';
import '../../core/widgets/widgets.dart';
import '../../data/providers.dart';
import '../journey/journey_screen.dart';
import '../shared/title_visuals.dart';

/// Banner (h200 art) for the sheet page; the drag handle sits on top.
class TitleSheetBanner extends ConsumerWidget {
  const TitleSheetBanner({super.key, required this.titleId});
  final String titleId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.watch(catalogueProvider).value;
    final t = c?.title(titleId);
    if (c == null || t == null) {
      return ColoredBox(color: context.mx.surfaceRaised);
    }
    final surface = context.mx.surface;
    return Stack(
      fit: StackFit.expand,
      children: [
        // Ends 2 short, so its smoothed edge never shows as a hairline.
        Positioned.fill(
          bottom: 2,
          child: TitleArt(data: titleArt(t, c.image, crop: PosterCrop.hero)),
        ),
        // The picture melts into the sheet, and the name sits on the seam.
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                surface.withValues(alpha: 0),
                surface.withValues(alpha: 0.75),
                surface,
              ],
              stops: const [0.45, 0.8, 0.96],
            ),
          ),
        ),
        Positioned(
          left: 20,
          right: 20,
          bottom: 4,
          child: Semantics(
            header: true,
            child: Text(
              t.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: MxText.lessonTitle.copyWith(color: context.mx.text),
            ),
          ),
        ),
      ],
    );
  }
}

class TitleSheet extends ConsumerWidget {
  const TitleSheet({super.key, required this.titleId});
  final String titleId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.mx;
    final catalogue = ref.watch(catalogueProvider);
    final t = catalogue.value?.title(titleId);
    if (catalogue.isLoading) return const TextSkeleton();
    if (t == null) {
      return ErrorState(
        title: 'No longer available',
        body: 'This topic is not in the library any more.',
        onRetry: () => ref.invalidate(catalogueProvider),
      );
    }

    final match = ref.watch(matchProvider);
    final pct = match.pctOf(titleId);
    final reason = match.reasonOf(titleId);
    final added = ref.watch(studyIdsProvider).contains(titleId);
    final rating = Rating.of(ref.watch(ratingMapProvider)[titleId]);
    final repo = ref.read(userStateRepositoryProvider);
    final tint = hexColor(t.tint);
    // Owner rule (S6 follow-up): Start until a lesson is marked read, then
    // Continue; Read again once every lesson is read. Start and Continue
    // open the journey map, the home of a title (FLOW 4); Read again opens
    // lesson 1 and the map sits under it.
    final progress = ref.watch(titleProgressProvider(titleId));
    final finished = progress.finished;
    final startLabel = finished
        ? 'Read again'
        : (progress.completed > 0 ? 'Continue' : 'Start');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: pct == null
                  ? const SizedBox.shrink()
                  : Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: '$pct% match',
                            style: MxText.buttonS.copyWith(
                              height: 1.3,
                              color: c.accentText,
                            ),
                          ),
                          if (reason != null)
                            TextSpan(
                              text: ', $reason',
                              style: MxText.sub.copyWith(
                                fontWeight: FontWeight.w400,
                                color: c.textMuted,
                              ),
                            ),
                        ],
                      ),
                    ),
            ),
            const SizedBox(width: 16),
            Text(
              lessonsMeta(t),
              style: MxText.sub.copyWith(color: c.textMuted),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Text(t.brief, style: MxText.bodyL.copyWith(color: c.text)),
        const SizedBox(height: 4),
        const SizedBox(height: 16),
        TintButton(
          label: startLabel,
          tint: tint,
          onPressed: t.lessonCount == 0
              ? null
              : finished
              ? () => openReader(
                  context,
                  ref,
                  titleId,
                  closeSheetFirst: true,
                  fromStart: true,
                )
              : () => openJourney(context, titleId, closeSheetFirst: true),
        ),
        if (finished && t.lessonCount > 0) ...[
          const SizedBox(height: 12),
          SecondaryButton(
            label: 'Your journey',
            icon: MxIcons.arrowRight,
            onPressed: () =>
                openJourney(context, titleId, closeSheetFirst: true),
          ),
        ],
        const SizedBox(height: 12),
        AccentOutlineButton.studyList(
          added: added,
          onPressed: () => repo.setOnStudyList(titleId, !added),
        ),
        const SizedBox(height: 24),
        RatingButtons(
          value: rating,
          onChanged: (r) => repo.setRating(titleId, r?.value),
        ),
      ],
    );
  }
}
