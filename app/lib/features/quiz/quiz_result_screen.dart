// Quiz result (DESIGN_SPEC 9.3.10, CONTRACTS 7.1). Reads the stored attempt,
// so it shows the same thing however it was reached. A v2 title (LESSON_FORMAT
// 4.3, 4.4) has two more: a mini quiz result (score and Continue) and the
// final test result (rating band, lessons to read again, Retake, Read again).
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/router.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../../core/widgets/widgets.dart';
import '../../data/db/app_database.dart';
import '../../data/models/title.dart';
import '../../data/providers.dart';
import '../../data/repositories/quiz_repository.dart';
import '../../domain/quiz/quiz_scoring.dart';
import '../../domain/quiz/quiz_sets.dart';
import '../journey/journey.dart' show JourneyKind, JourneyNode;
import '../journey/journey_screen.dart' show journeyProvider;
import '../reader/reader_screen.dart';
import '../shared/title_visuals.dart';
import 'quiz_providers.dart';
import 'quiz_widgets.dart';
import 'title_quizzes.dart';

class QuizResultScreen extends ConsumerStatefulWidget {
  const QuizResultScreen({super.key, required this.titleId, this.attemptId});

  final String titleId;

  /// Null shows the title's latest attempt.
  final int? attemptId;

  @override
  ConsumerState<QuizResultScreen> createState() => _QuizResultScreenState();
}

class _QuizResultScreenState extends ConsumerState<QuizResultScreen> {
  late Future<(TitleDetail, QuizResultRow?)> _data = _load();

  Future<(TitleDetail, QuizResultRow?)> _load() async {
    final repo = ref.read(quizRepositoryProvider);
    final detail = await ref.read(titleDetailProvider(widget.titleId).future);
    return (detail, await repo.result(widget.titleId, widget.attemptId));
  }

  void _tryAgain() => context.pushReplacement(
    AppRoute.quiz.location({'titleId': widget.titleId}),
  );

  /// The Reader at the first missed question that names a lesson still in
  /// the title; the Lessons list when none does.
  void _review(TitleDetail d, QuizResultRow r) {
    final byId = {for (final q in d.quiz) q.id: q};
    for (final id in r.missedIds) {
      final lessonId = byId[id]?.lessonId;
      if (lessonId != null && d.lesson(lessonId) != null) {
        context.pushReplacement(
          AppRoute.reader.location({'titleId': d.id, 'lessonId': lessonId}),
        );
        return;
      }
    }
    showLessonsList(context, ref, d, '');
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        QuizTopBar(titleId: widget.titleId),
        Expanded(
          child: FutureBuilder(
            future: _data,
            builder: (context, snap) {
              if (snap.hasError) {
                return Center(
                  child: ErrorState(
                    onRetry: () => setState(() => _data = _load()),
                  ),
                );
              }
              final data = snap.data;
              if (data == null) {
                return const Padding(
                  padding: EdgeInsets.all(20),
                  child: TextSkeleton(lines: 6),
                );
              }
              final (detail, row) = data;
              final key = row == null || !detail.hasQuizSets
                  ? null
                  : detail.quizKeyOf(row.shownIds);
              if (row == null) {
                return Center(
                  child: EmptyState(
                    art: TitleArt(data: titleArt(detail.summary, detail.image)),
                    title: 'No result yet',
                    body: 'Take the quiz and your score lands here.',
                    actionLabel: 'Take the quiz',
                    onAction: _tryAgain,
                  ),
                );
              }
              if (key == finalQuizKey) {
                return _finalResult(context, detail, row);
              }
              if (key != null) return _miniResult(context, key, row);
              return _result(context, detail, row);
            },
          ),
        ),
      ],
    );
  }

  Widget _result(BuildContext context, TitleDetail d, QuizResultRow r) {
    final c = context.mx;
    final byId = {for (final q in d.quiz) q.id: q};
    final missed = r.missedIds.toSet();
    // A question removed by a content update drops out of the list; the
    // stored score stays.
    final shown = [
      for (final id in r.shownIds)
        if (byId[id] != null) byId[id]!,
    ];
    // Only on arrival from "See result", so reopening a result never replays
    // it. Reduced motion skips it.
    final celebrate =
        widget.attemptId != null &&
        celebratesQuizScore(r.score) &&
        !MxMotion.reduced(context);
    final content = SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Max(
              celebratesQuizScore(r.score) ? MaxPose.cheer : MaxPose.point,
              height: 104,
            ),
          ),
          const SizedBox(height: 8),
          Semantics(
            header: true,
            child: Text(
              '${r.score} out of ${r.total}',
              textAlign: TextAlign.center,
              style: MxText.scoreXL.copyWith(color: c.accentText),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            quizResultMessage(r.score),
            textAlign: TextAlign.center,
            style: MxText.readerHeading.copyWith(color: c.text),
          ),
          const SizedBox(height: 16),
          for (final q in shown) ...[
            QuizReviewRow(question: q, missed: missed.contains(q.id)),
            const SizedBox(height: 8),
          ],
          const SizedBox(height: 12),
          PrimaryButton(label: 'Try 6 new questions', onPressed: _tryAgain),
          if (missed.isNotEmpty) ...[
            const SizedBox(height: 10),
            SecondaryButton(
              label: 'Review lessons you missed',
              onPressed: () => _review(d, r),
            ),
          ],
        ],
      ),
    );
    return Stack(
      fit: StackFit.expand,
      children: [
        content,
        if (celebrate)
          const IgnorePointer(child: Confetti()),
      ],
    );
  }

  /// Continue: the next step of the journey in place of this result; back
  /// to where the quiz was opened from when every step is done.
  void _continue(String key) {
    final next = ref.read(journeyProvider(widget.titleId)).value?.next;
    if (next == null || next.quiz == key) {
      context.pop();
      return;
    }
    final t = widget.titleId;
    if (next.lesson case final l?) {
      context.pushReplacement(
        AppRoute.reader.location({'titleId': t, 'lessonId': l.id}),
      );
    } else if (next.quiz case final q?) {
      context.pushReplacement(
        AppRoute.journeyQuiz.location({'titleId': t, 'quiz': q}),
      );
    }
  }

  Widget _miniResult(BuildContext context, String key, QuizResultRow r) {
    final c = context.mx;
    final cat = ref.watch(catalogueProvider).value;
    final title = cat?.title(widget.titleId);
    final nodes =
        ref.watch(journeyProvider(widget.titleId)).value?.nodes ??
        const <JourneyNode>[];
    final here = nodes.indexWhere((n) => n.quiz == key);
    // The quiz just done, what is next, and the one after.
    final rows = here < 0
        ? const <JourneyNode>[]
        : nodes.skip(here).take(3).toList();
    final low = isLowScore(r.score, r.total);
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  height: 128,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Max(
                        low ? MaxPose.shrug : MaxPose.celebrate,
                        height: 108,
                      ),
                      if (title != null)
                        PopIn(
                          order: 1,
                          child: Transform.rotate(
                            angle: 0.14,
                            child: PosterCard(
                              data: posterData(title, cat!),
                              width: 72,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                Semantics(
                  header: true,
                  child: Text(
                    low ? tryAgainMessage : 'Nice work',
                    textAlign: TextAlign.center,
                    style: MxText.display.copyWith(color: c.text),
                  ),
                ),
                const SizedBox(height: 10),
                CountUp(
                  value: r.score,
                  builder: (_, n) => Text(
                    '$n of ${r.total}',
                    textAlign: TextAlign.center,
                    style: MxText.cardTitle.copyWith(color: c.accentText),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  r.score == r.total
                      ? 'Every answer right.'
                      : r.missedIds.length == 1
                      ? 'One to look at again.'
                      : '${r.missedIds.length} to look at again.',
                  textAlign: TextAlign.center,
                  style: MxText.bodyL.copyWith(color: c.textMuted),
                ),
                const SizedBox(height: 24),
                for (final (i, n) in rows.indexed) ...[
                  if (i > 0) const SizedBox(height: 12),
                  Enter(
                    order: i + 2,
                    child: _StepRow(
                      node: n,
                      titleId: widget.titleId,
                      order: i,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
          child: low
              ? Column(
                  children: [
                    PrimaryButton(
                      label: 'Try again',
                      onPressed: () => _retake(key),
                    ),
                    MxTextButton(
                      label: 'Continue',
                      style: MxTextButtonStyle.plain,
                      onPressed: () => _continue(key),
                    ),
                  ],
                )
              : PrimaryButton(
                  label: 'Continue',
                  onPressed: () => _continue(key),
                ),
        ),
      ],
    );
  }

  void _retake(String key) => context.pushReplacement(
    AppRoute.journeyQuiz.location({
      'titleId': widget.titleId,
      'quiz': key,
    }),
  );

  void _read(Lesson l, [int? page]) {
    final location = AppRoute.reader.location({
      'titleId': widget.titleId,
      'lessonId': l.id,
    });
    context.push(page == null ? location : '$location?page=$page');
  }

  /// "Read again": the lesson and page of the first missed question, or
  /// lesson 1 when nothing was missed.
  void _readAgain(TitleDetail d, QuizResultRow r) {
    final byId = {for (final q in d.quiz) q.id: q};
    for (final id in r.missedIds) {
      final q = byId[id];
      final lesson = q?.lessonId == null ? null : d.lesson(q!.lessonId!);
      if (lesson != null) return _read(lesson, q!.page);
    }
    _read(d.lessons.first);
  }

  Widget _finalResult(BuildContext context, TitleDetail d, QuizResultRow r) {
    final c = context.mx;
    final band = ratingBand(r.score, r.total);
    final reread = d.lessonsToReread(r.missedIds);
    final celebrate =
        widget.attemptId != null &&
        band == RatingBand.master &&
        !MxMotion.reduced(context);
    final content = SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (ref.watch(catalogueProvider).value case final cat?)
            Center(child: IdeaDeck(cover: posterData(d.summary, cat))),
          const SizedBox(height: 20),
          Text('Final test', style: MxText.sub.copyWith(color: c.textMuted)),
          const SizedBox(height: 6),
          Semantics(
            header: true,
            child: Text(
              band.label,
              style: MxText.scoreXL.copyWith(color: c.accentText),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '${r.score} of ${r.total} \u00b7 ${scorePercent(r.score, r.total)}%',
            style: MxText.rowTitle.copyWith(color: c.text),
          ),
          const SizedBox(height: 6),
          Text(
            isLowScore(r.score, r.total) ? tryAgainMessage : band.line,
            style: MxText.readerHeading.copyWith(color: c.text),
          ),
          if (reread.isNotEmpty) ...[
            const SizedBox(height: 20),
            Semantics(
              header: true,
              child: Text(
                'Read these again',
                style: MxText.rowTitle.copyWith(color: c.text),
              ),
            ),
            const SizedBox(height: 8),
            for (final l in reread) ...[
              _RereadRow(lesson: l, onTap: () => _read(l)),
              const SizedBox(height: 8),
            ],
          ],
          const SizedBox(height: 16),
          PrimaryButton(label: 'Retake', onPressed: () => _retake(finalQuizKey),
          ),
          const SizedBox(height: 10),
          SecondaryButton(
            label: 'Read again',
            onPressed: d.lessons.isEmpty ? null : () => _readAgain(d, r),
          ),
        ],
      ),
    );
    return Stack(
      fit: StackFit.expand,
      children: [
        content,
        if (celebrate)
          const IgnorePointer(child: Confetti()),
      ],
    );
  }
}

/// One step on the way: done with a tick, next with a gold edge, later dim.
class _StepRow extends ConsumerWidget {
  const _StepRow({
    required this.node,
    required this.titleId,
    required this.order,
  });

  final JourneyNode node;
  final String titleId;

  /// 0 = just done, 1 = next, 2 = after that.
  final int order;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.mx;
    final cat = ref.watch(catalogueProvider).value;
    final title = cat?.title(titleId);
    final lesson = node.kind == JourneyKind.lesson;
    return Opacity(
      opacity: order == 2 ? 0.55 : 1,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: BorderRadius.circular(MxRadius.emptyArt),
          border: Border.all(
            color: order == 1 ? c.accent : c.surface,
            width: 2,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              clipBehavior: Clip.antiAlias,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: c.surfaceRaised,
                borderRadius: BorderRadius.circular(lesson ? 24 : 16),
              ),
              child: lesson && title != null
                  ? TitleArt(
                      data: titleArt(
                        title,
                        cat!.image,
                        crop: PosterCrop.square,
                      ),
                    )
                  : MxIcon(MxIcons.trophy, size: 22, color: c.accentText),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    order == 0 ? '${node.label} done' : node.label,
                    style: MxText.sub.copyWith(color: c.textMuted),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    node.description,
                    style: MxText.rowTitle.copyWith(
                      height: 1.25,
                      color: c.text,
                    ),
                  ),
                ],
              ),
            ),
            if (order < 2)
              MxIcon(
                order == 0 ? MxIcons.check : MxIcons.chevronRight,
                size: 20,
                strokeWidth: order == 0 ? 3 : 2,
                color: order == 0 ? c.success : c.textMuted,
              ),
          ],
        ),
      ),
    );
  }
}

/// A lesson to read again: "Lesson 3" and its heading, opens the reader.
class _RereadRow extends StatelessWidget {
  const _RereadRow({required this.lesson, required this.onTap});

  final Lesson lesson;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.mx;
    return Semantics(
      button: true,
      label: 'Lesson ${lesson.index}: ${lesson.heading}',
      hint: 'Opens the lesson',
      excludeSemantics: true,
      child: Material(
        color: c.surface,
        borderRadius: BorderRadius.circular(MxRadius.thumb),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(MxRadius.thumb),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: MxSpace.minTouch),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Lesson ${lesson.index}',
                          style: MxText.caption.copyWith(color: c.accentText),
                        ),
                        Text(
                          lesson.heading,
                          style: MxText.rowTitle.copyWith(color: c.text),
                        ),
                      ],
                    ),
                  ),
                  MxIcon(MxIcons.chevronRight, size: 20, color: c.textMuted),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
