// Journey map, the home of a title (FLOW 4): a winding path of lessons,
// a mini quiz after every 2 lessons and the final test. Nothing is locked:
// every node opens at any time. Continue opens the next unfinished node.
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/router.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../../core/widgets/widgets.dart';
import '../../data/api/api_error.dart';
import '../../data/db/app_database.dart';
import '../../data/providers.dart';
import '../quiz/quiz_providers.dart' show quizResultsProvider;
import '../quiz/title_quizzes.dart';
import '../shared/title_visuals.dart';
import 'journey.dart';

/// The journey of [titleId] with live done states.
final journeyProvider = Provider.family<AsyncValue<Journey>, String>((
  ref,
  titleId,
) {
  final detail = ref.watch(titleDetailProvider(titleId));
  final rows = ref.watch(progressProvider).value ?? const <LessonProgressRow>[];
  final results =
      ref.watch(quizResultsProvider).value ?? const <QuizResultRow>[];
  return detail.whenData((d) {
    final best = d.bestAttempts(results);
    return buildJourney(
      lessons: d.lessons,
      readLessonIds: {
        for (final r in rows)
          if (r.titleId == titleId && r.completedAt != null) r.lessonId,
      },
      doneQuizzes: best.keys.toSet(),
      results: {
        for (final e in best.entries)
          e.key: bestLine(e.key, e.value, sets: d.hasQuizSets),
      },
      miniQuizzes: d.hasQuizSets,
    );
  });
});

/// Opens what a node points at: the reader or the quiz screen.
void openJourneyNode(BuildContext context, String titleId, JourneyNode n) {
  final router = GoRouter.of(context);
  if (n.lesson case final l?) {
    router.push(
      AppRoute.reader.location({'titleId': titleId, 'lessonId': l.id}),
    );
  } else if (n.quiz case final q?) {
    router.push(AppRoute.journeyQuiz.location({'titleId': titleId, 'quiz': q}));
  }
}

class JourneyScreen extends ConsumerWidget {
  const JourneyScreen({super.key, required this.titleId});

  final String titleId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = ref.watch(catalogueProvider).value?.title(titleId);
    final journey = ref.watch(journeyProvider(titleId));

    return Column(
      children: [
        MxPushedTopBar(
          kicker: summary?.name,
          title: 'Your journey',
          onBack: () => context.pop(),
        ),
        Expanded(
          child: journey.when(
            // Retrying after an error shows the skeleton, not the old error.
            skipLoadingOnRefresh: journey.hasValue,
            loading: () => const Padding(
              padding: EdgeInsets.all(20),
              child: TextSkeleton(lines: 8),
            ),
            error: (error, _) {
              void retry() => ref.invalidate(titleDetailProvider(titleId));
              return isOfflineError(error)
                  ? ErrorState(
                      title: 'Not available offline',
                      body: 'Connect to the internet to open this topic.',
                      offline: true,
                      onRetry: retry,
                    )
                  : ErrorState(
                      title: 'Could not open this topic',
                      body:
                          'Something went wrong on our side. '
                          'Try again in a moment.',
                      onRetry: retry,
                    );
            },
            data: (j) => j.nodes.isEmpty
                ? EmptyState(
                    title: 'No lessons yet',
                    body: 'This topic is still being written.',
                    actionLabel: 'Go back',
                    onAction: () => context.pop(),
                  )
                : _JourneyBody(titleId: titleId, journey: j),
          ),
        ),
      ],
    );
  }
}

class _JourneyBody extends StatefulWidget {
  const _JourneyBody({
    required this.titleId,
    required this.journey,
  });

  final String titleId;
  final Journey journey;

  @override
  State<_JourneyBody> createState() => _JourneyBodyState();
}

class _JourneyBodyState extends State<_JourneyBody> {
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    // Open on the next step, a little above the middle.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      final i = widget.journey.nodes.indexWhere(
        (n) => n.state == JourneyState.current,
      );
      final p = _scroll.position;
      final y = i * JourneyPath.stepOf(context) - p.viewportDimension * 0.35;
      if (y > 0) _scroll.jumpTo(y.clamp(0, p.maxScrollExtent));
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.mx;
    final journey = widget.journey;
    final next = journey.next;
    final first = journey.nodes.first;
    void open(JourneyNode n) => openJourneyNode(context, widget.titleId, n);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              MxProgressBar(
                value: journey.lessonCount == 0
                    ? 0
                    : journey.lessonsDone / journey.lessonCount,
                fill: c.success,
                quiz: true,
              ),
              const SizedBox(height: 8),
              Text(
                '${journey.lessonsDone} of ${journey.lessonCount} lessons read',
                style: MxText.sub.copyWith(color: c.textMuted),
              ),
            ],
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            controller: _scroll,
            padding: const EdgeInsets.only(top: 8, bottom: 16),
            child: JourneyPath(
              nodes: journey.nodes,
              titleId: widget.titleId,
              onOpen: open,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: c.surfaceRaised,
              borderRadius: BorderRadius.circular(30),
            ),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(6, 0, 6, 12),
                    child: Text.rich(
                      TextSpan(
                        text: next == null ? 'All done' : next.label,
                        style: MxText.sub.copyWith(color: c.textMuted),
                        children: [
                          TextSpan(
                            text:
                                '\n${next?.description ?? 'Start over any time'}',
                            style: MxText.rowTitle.copyWith(
                              height: 1.35,
                              color: c.text,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Semantics(
                    hint: next == null
                        ? 'Opens lesson 1'
                        : 'Opens ${next.label}: ${next.description}',
                    child: TintButton(
                      label: next == null ? 'Read again' : 'Continue',
                      tint: c.accent,
                      onPressed: () => open(next ?? first),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// The steps strung along a curve that swings from side to side. The part
/// already walked is drawn in green.
class JourneyPath extends StatelessWidget {
  const JourneyPath({
    super.key,
    required this.nodes,
    required this.titleId,
    required this.onOpen,
  });

  final List<JourneyNode> nodes;
  final String titleId;
  final ValueChanged<JourneyNode> onOpen;

  /// Where each step sits across the width; the pattern repeats.
  static const _swing = [0.44, 0.63, 0.71, 0.55, 0.36, 0.2, 0.18, 0.31];

  /// Height of one step at the current text size.
  static double stepOf(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(104);

  @override
  Widget build(BuildContext context) {
    final c = context.mx;
    final step = stepOf(context);
    return LayoutBuilder(
      builder: (context, box) {
        final centres = [
          for (var i = 0; i < nodes.length; i++)
            Offset(
              box.maxWidth * _swing[i % _swing.length],
              step * i + step / 2,
            ),
        ];
        // Walked as far as the last step of the unbroken run of done ones.
        var walked = 0;
        while (walked < nodes.length && nodes[walked].isDone) {
          walked++;
        }
        return SizedBox(
          height: step * nodes.length,
          // The last steps of the walk draw themselves on opening.
          child: PlayOnce(
            delay: const Duration(milliseconds: 200),
            duration: const Duration(milliseconds: 900),
            builder: (_, t, child) => CustomPaint(
              painter: _PathPainter(
                centres: centres,
                walked: walked - (walked < 3 ? walked : 3) * (1 - t),
                done: c.success,
                ahead: c.surfaceRaised,
              ),
              child: child,
            ),
            child: Column(
              children: [
                for (final (i, n) in nodes.indexed)
                  SizedBox(
                    height: step,
                    child: JourneyNodeTile(
                      node: n,
                      titleId: titleId,
                      centre: centres[i].dx,
                      width: box.maxWidth,
                      onTap: () => onOpen(n),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _PathPainter extends CustomPainter {
  _PathPainter({
    required this.centres,
    required this.walked,
    required this.done,
    required this.ahead,
  });

  final List<Offset> centres;

  /// Steps walked; a fraction is part of the way to the next.
  final double walked;
  final Color done;
  final Color ahead;

  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 1; i < centres.length; i++) {
      final a = centres[i - 1], b = centres[i];
      final mid = (a.dy + b.dy) / 2;
      final path = Path()
        ..moveTo(a.dx, a.dy)
        ..cubicTo(a.dx, mid, b.dx, mid, b.dx, b.dy);
      Paint line(Color color) => Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.round;
      final part = walked - (i - 1);
      if (part < 1) canvas.drawPath(path, line(ahead));
      if (part >= 1) {
        canvas.drawPath(path, line(done));
      } else if (part > 0) {
        final m = path.computeMetrics().first;
        canvas.drawPath(m.extractPath(0, m.length * part), line(done));
      }
    }
  }

  @override
  bool shouldRepaint(_PathPainter old) =>
      old.walked != walked ||
      old.done != done ||
      old.ahead != ahead ||
      !listEquals(old.centres, centres);
}

/// One step: a round picture for a lesson, a squarer one with a cup for a
/// quiz, and its name on the roomier side.
class JourneyNodeTile extends ConsumerWidget {
  const JourneyNodeTile({
    super.key,
    required this.node,
    required this.titleId,
    required this.centre,
    required this.width,
    required this.onTap,
  });

  final JourneyNode node;
  final String titleId;

  /// Centre of the picture across [width].
  final double centre;
  final double width;
  final VoidCallback onTap;

  static const _size = 68.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.mx;
    final current = node.state == JourneyState.current;
    final done = node.isDone;
    final quiz = node.kind != JourneyKind.lesson;
    final ring = done ? c.success : (current ? c.accent : c.surfaceRaised);
    final cat = ref.watch(catalogueProvider).value;
    final title = cat?.title(titleId);

    final face = Container(
      width: _size,
      height: _size,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(quiz ? 22 : _size / 2),
      ),
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(quiz ? 22 : _size / 2),
        border: Border.all(color: ring, width: current ? 4 : 3),
      ),
      child: quiz || title == null
          ? Center(
              child: MxIcon(
                quiz ? MxIcons.trophy : MxIcons.book,
                size: 28,
                color: done || current ? c.accentText : c.textMuted,
              ),
            )
          // Steps still ahead are dimmed, never locked.
          : Opacity(
              opacity: done || current ? 1 : 0.55,
              child: TitleArt(
                data: titleArt(title, cat!.image, crop: PosterCrop.square),
              ),
            ),
    );

    final right = centre < width / 2;
    final label = Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: right
          ? CrossAxisAlignment.start
          : CrossAxisAlignment.end,
      children: [
        Text(
          node.label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: MxText.caption.copyWith(
            color: current ? c.accentText : c.textMuted,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          node.description,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          textAlign: right ? TextAlign.start : TextAlign.end,
          style: MxText.hint.copyWith(
            height: 1.25,
            color: done || current ? c.text : c.textMuted,
          ),
        ),
        if (node.result case final result?) ...[
          const SizedBox(height: 2),
          Text(
            'Best: $result',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: MxText.caption.copyWith(color: c.accentText),
          ),
        ],
      ],
    );

    const gap = _size / 2 + 14;
    return Semantics(
      button: true,
      selected: current,
      label: node.semanticsLabel,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        overlayColor: WidgetStatePropertyAll(c.text.withValues(alpha: 0.06)),
        child: Stack(
          children: [
            Positioned(
              left: centre - _size / 2,
              top: 0,
              bottom: 0,
              child: Center(
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    if (current) _Glow(size: _size, round: !quiz),
                    face,
                    if (done)
                      Positioned(
                        right: -3,
                        bottom: -3,
                        child: Container(
                          width: 26,
                          height: 26,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: c.success,
                            border: Border.all(color: c.bg, width: 3),
                          ),
                          child: MxIcon(
                            MxIcons.check,
                            size: 13,
                            strokeWidth: 3.5,
                            color: c.bg,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            Positioned(
              left: right ? centre + gap : 16,
              right: right ? 16 : width - centre + gap,
              top: 0,
              bottom: 0,
              child: label,
            ),
          ],
        ),
      ),
    );
  }
}

/// A ring that swells out of the next step three times, then rests.
class _Glow extends StatelessWidget {
  const _Glow({required this.size, required this.round});

  final double size;
  final bool round;

  @override
  Widget build(BuildContext context) {
    final color = context.mx.accent;
    return PlayOnce(
      delay: const Duration(milliseconds: 900),
      duration: const Duration(milliseconds: 3600),
      curve: Curves.linear,
      builder: (_, t, _) {
        final wave = t >= 1 ? 1.0 : (t * 3) % 1;
        return Transform.scale(
          scale: 1 + 0.38 * Curves.easeOut.transform(wave),
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(round ? size / 2 : 22),
              color: color.withValues(alpha: t == 0 ? 0 : 0.4 * (1 - wave)),
            ),
          ),
        );
      },
    );
  }
}

/// Opens the journey map of [titleId] (from the title sheet, the finish
/// screen and the reader).
Future<void> openJourney(
  BuildContext context,
  String titleId, {
  bool closeSheetFirst = false,
}) async {
  final router = GoRouter.of(context);
  if (closeSheetFirst && router.canPop()) router.pop();
  await router.push(AppRoute.journey.location({'titleId': titleId}));
}
