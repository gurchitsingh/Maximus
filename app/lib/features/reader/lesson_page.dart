// One page of a v2 lesson (LESSON_FORMAT_RULES 2, 4, 11): the page image
// when its file exists, 1 or 2 paragraphs at the reader text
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
    this.leadIn = false,
    this.showSources = false,
  });

  final TitleDetail detail;
  final Lesson lesson;
  final LessonPage page;

  /// Sets the first sentence in bold, on the first page.
  final bool leadIn;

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
        for (final (i, p) in page.paragraphs.indexed) ...[
          Padding(
            padding: const EdgeInsets.only(bottom: MxReading.paragraphGap),
            child: i == 0 && leadIn
                ? _LeadIn(p, style: para)
                : Text(p, style: para),
          ),
          if (i == 0 && img != null) ...[
            const SizedBox(height: 6),
            LessonImage(detail: detail, image: img),
            const SizedBox(height: 14),
          ],
        ],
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

/// A paragraph whose first sentence stands out.
class _LeadIn extends StatelessWidget {
  const _LeadIn(this.text, {required this.style});

  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    // A sentence ends at a stop followed by a capital, so "c. 800" and
    // "St. Peter" at the very start do not cut it short.
    final m = RegExp(r'^.{24,}?[.!?](?=\s+[A-Z])').firstMatch(text);
    if (m == null) return Text(text, style: style);
    return Text.rich(
      style: style,
      TextSpan(
        children: [
          TextSpan(
            text: text.substring(0, m.end),
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          TextSpan(text: text.substring(m.end)),
        ],
      ),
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
      label,
      style: MxText.caption.copyWith(
        color: key ? c.accentText : c.textMuted,
        fontWeight: FontWeight.w800,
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
