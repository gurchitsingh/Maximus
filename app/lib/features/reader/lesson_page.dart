// One page of a v2 lesson (LESSON_FORMAT_RULES 2, 4, 11): the page image
// when its file exists, the heading, 1 or 2 paragraphs at the reader text
// size, and at most one block card. A page whose image is not made yet
// renders exactly like a page without one: no gap, no placeholder.
import 'package:material_ui/material_ui.dart';

import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../../core/widgets/widgets.dart';
import '../../data/models/title.dart';
import 'lesson_body.dart';

/// The served image of [page], or null (no brief, or no file yet).
ContentImage? pageImage(TitleDetail detail, LessonPage page) =>
    detail.image(page.image?.id);

/// What read-aloud speaks for a paged lesson: the heading, then per page
/// its text followed by its block, in order.
String pagedSpeech(Lesson lesson) {
  final out = StringBuffer('${lesson.heading}.\n');
  for (final p in lesson.pages) {
    for (final para in p.paragraphs) {
      out.writeln(para);
    }
    for (final b in p.blocks) {
      if (b.label case final label?) out.writeln('$label. ${b.text}');
    }
  }
  return out.toString().trim();
}

class LessonPageContent extends StatelessWidget {
  const LessonPageContent({
    super.key,
    required this.detail,
    required this.lesson,
    required this.page,
    this.showSources = false,
  });

  final TitleDetail detail;
  final Lesson lesson;
  final LessonPage page;

  /// The attribution lines, on the last page.
  final bool showSources;

  @override
  Widget build(BuildContext context) {
    final c = context.mx;
    final para = Theme.of(context)
        .extension<MxReading>()!
        .paragraph
        .copyWith(color: c.text);
    final img = pageImage(detail, page);

    final ids = lesson.sourceIds.isNotEmpty
        ? lesson.sourceIds
        : {
            for (final p in lesson.pages) ...[
              ...p.sourceIds,
              for (final b in p.blocks) ...b.sourceIds,
            ],
          }.toList();
    final textSources = [
      for (final id in ids)
        if (detail.source(id) case final s? when s.role == 'text') s,
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (img != null) ...[
          LessonImage(detail: detail, image: img),
          const SizedBox(height: 8),
        ],
        Semantics(
          header: true,
          child: Text(
            lesson.heading,
            style: MxText.lessonTitle.copyWith(color: c.text),
          ),
        ),
        const SizedBox(height: 14),
        for (final p in page.paragraphs)
          Padding(
            padding: const EdgeInsets.only(bottom: MxReading.paragraphGap),
            child: Text(p, style: para),
          ),
        for (final b in page.blocks)
          if (b.label != null)
            Padding(
              padding: const EdgeInsets.only(top: 6, bottom: 12),
              child: LessonBlockCard(block: b),
            ),
        if (showSources)
          for (final s in textSources)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: SourceAttribution(source: s),
            ),
      ],
    );
  }
}

/// "Key point" (gold accent) or "Behind the story" (softer, neutral paper
/// with a small book icon). Two colours (LESSON_FORMAT_RULES, open question 2).
class LessonBlockCard extends StatelessWidget {
  const LessonBlockCard({super.key, required this.block});

  final LessonBlock block;

  @override
  Widget build(BuildContext context) {
    final c = context.mx;
    final key = block.isKey;
    final label = block.label ?? '';
    final heading = Text(
      key ? label.toUpperCase() : label,
      style: MxText.caption.copyWith(
        color: key ? c.accentText : c.textMuted,
        fontWeight: FontWeight.w800,
        letterSpacing: key ? 1.2 : null,
      ),
    );
    final text = Theme.of(context)
        .extension<MxReading>()!
        .paragraph
        .copyWith(color: c.text, fontWeight: key ? FontWeight.w600 : null);
    return Semantics(
      container: true,
      label: '$label. ${block.text}',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
        decoration: BoxDecoration(
          color: key ? c.accentContainer : c.surfaceRaised,
          borderRadius: BorderRadius.circular(MxRadius.tile),
          border: Border(
            left: BorderSide(
              color: key ? c.accent : c.textMuted,
              width: key ? 4 : 2,
            ),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (!key) ...[
                  MxIcon(MxIcons.book, size: 16, color: c.textMuted),
                  const SizedBox(width: 6),
                ],
                Flexible(
                  child: key
                      ? DrawnUnderline(color: c.accentOnLight, child: heading)
                      : heading,
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(block.text, style: text),
          ],
        ),
      ),
    );
  }
}

/// "Page 1 of 2" with dots and previous / next page buttons, so the pages
/// work without a swipe (TalkBack, switch access).
class PageIndicator extends StatelessWidget {
  const PageIndicator({
    super.key,
    required this.page,
    required this.count,
    required this.onPrevious,
    required this.onNext,
  });

  /// 0-based.
  final int page;
  final int count;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    final c = context.mx;
    return Row(
      children: [
        MxIconButton(
          icon: MxIcons.chevronLeft,
          size: 20,
          label: 'Previous page',
          onPressed: onPrevious,
        ),
        Expanded(
          child: Semantics(
            liveRegion: true,
            label: 'Page ${page + 1} of $count',
            excludeSemantics: true,
            child: Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 10,
              children: [
                Text(
                  'Page ${page + 1} of $count',
                  style: MxText.meta.copyWith(color: c.textMuted),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var i = 0; i < count; i++)
                      Container(
                        width: i == page ? 18 : 7,
                        height: 7,
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        decoration: BoxDecoration(
                          color: i == page ? c.accent : c.divider,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
        MxIconButton(
          icon: MxIcons.chevronRight,
          size: 20,
          label: 'Next page',
          onPressed: onNext,
        ),
      ],
    );
  }
}
