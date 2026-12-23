// Topic sheet: the book, how far along it is, what it covers, Start, study
// list, Love it, Like it or Dislike, then topics from the same era. Leaders and
// thinkers get the same sheet until S5 builds the person sheet (12.5).
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/router.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../../core/widgets/widgets.dart';
import '../../data/providers.dart';
import '../journey/journey_screen.dart';
import '../shared/title_visuals.dart';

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
    // Owner rule (S6 follow-up): Start until a lesson is marked read, then
    // Continue; Read again once every lesson is read. Start and Continue
    // open the journey map, the home of a title (FLOW 4); Read again opens
    // lesson 1 and the map sits under it.
    final progress = ref.watch(titleProgressProvider(titleId));
    final finished = progress.finished;
    final startLabel = finished
        ? 'Read again'
        : (progress.completed > 0 ? 'Continue' : 'Start');

    final cat = catalogue.value!;
    final era = cat.groups
        .where((g) => g.key == t.group)
        .map((g) => g.label)
        .firstOrNull;
    final related = [
      for (final o in cat.titles)
        if (o.kind == 'topic' && o.id != t.id && o.group == t.group) o,
    ].take(6).toList();
    final minutes = t.lessonCount == 0
        ? 0
        : (t.readingMinutes / t.lessonCount).ceil();
    final reading = finished || progress.completed > 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox(height: 6),
        Center(
          child: PopIn(
            child: PosterCard(data: posterData(t, cat), width: 164),
          ),
        ),
        if (reading) ...[
          const SizedBox(height: 18),
          Center(
            child: SizedBox(
              width: 190,
              child: Row(
                spacing: 10,
                children: [
                  Expanded(
                    child: MxProgressBar(
                      value: progress.fraction,
                      fill: c.success,
                    ),
                  ),
                  Text(
                    '${(progress.fraction * 100).round()}%',
                    style: MxText.sub.copyWith(color: c.textMuted),
                  ),
                ],
              ),
            ),
          ),
        ],
        const SizedBox(height: 20),
        Semantics(
          header: true,
          child: Text(
            t.name,
            textAlign: TextAlign.center,
            style: MxText.onboardTitle.copyWith(color: c.text),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          t.brief,
          textAlign: TextAlign.center,
          style: MxText.bodyL.copyWith(color: c.text),
        ),
        if (era != null) ...[
          const SizedBox(height: 14),
          Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: c.accentContainer,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                era,
                style: MxText.sub.copyWith(color: c.accentText),
              ),
            ),
          ),
        ],
        if (pct != null) ...[
          const SizedBox(height: 14),
          Text(
            reason == null ? '$pct% match' : '$pct% match, $reason',
            textAlign: TextAlign.center,
            style: MxText.sub.copyWith(
              fontWeight: FontWeight.w400,
              color: c.textMuted,
            ),
          ),
        ],
        const SizedBox(height: 22),
        Row(
          spacing: 12,
          children: [
            Expanded(
              child: _Tile(
                label: 'Lessons',
                value: '${t.lessonCount}',
                icon: MxIcons.cards,
              ),
            ),
            Expanded(
              child: _Tile(
                label: 'Each one',
                value: '$minutes min',
                icon: MxIcons.book,
              ),
            ),
          ],
        ),
        const SizedBox(height: 22),
        TintButton(
          label: startLabel,
          tint: c.accent,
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
        const SizedBox(height: 28),
        RatingButtons(
          value: rating,
          onChanged: (r) => repo.setRating(titleId, r?.value),
        ),
        if (related.isNotEmpty) ...[
          const SizedBox(height: 32),
          Semantics(
            header: true,
            child: Text(
              'Related topics',
              style: MxText.section.copyWith(color: c.text),
            ),
          ),
          const SizedBox(height: 14),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            child: Row(
              spacing: 12,
              children: [
                for (final o in related)
                  PosterCard(
                    data: posterData(o, cat),
                    width: 112,
                    onTap: () => context.pushReplacement(
                      AppRoute.titleSheet.location({'titleId': o.id}),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// "Lessons 12": a small label over a number, with its picture.
class _Tile extends StatelessWidget {
  const _Tile({required this.label, required this.value, required this.icon});

  final String label;
  final String value;
  final MxIcons icon;

  @override
  Widget build(BuildContext context) {
    final c = context.mx;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      decoration: BoxDecoration(
        color: c.surfaceRaised,
        borderRadius: BorderRadius.circular(MxRadius.emptyArt),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: MxText.sub.copyWith(
                    fontWeight: FontWeight.w400,
                    color: c.textMuted,
                  ),
                ),
                const SizedBox(height: 2),
                Text(value, style: MxText.option.copyWith(color: c.text)),
              ],
            ),
          ),
          MxIcon(icon, size: 26, color: c.accentText),
        ],
      ),
    );
  }
}
