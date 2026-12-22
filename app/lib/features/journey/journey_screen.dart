// Journey map, the home of a title (FLOW 4): a vertical path of lessons,
// a mini quiz after every 2 lessons and the final test. Nothing is locked:
// every node opens at any time. Continue opens the next unfinished node.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/router.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../../core/util/colors.dart';
import '../../core/widgets/widgets.dart';
import '../../data/api/api_error.dart';
import '../../data/db/app_database.dart';
import '../../data/providers.dart';
import '../quiz/quiz_providers.dart' show quizResultsProvider;
import '../quiz/title_quizzes.dart';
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
    final c = context.mx;
    final summary = ref.watch(catalogueProvider).value?.title(titleId);
    final journey = ref.watch(journeyProvider(titleId));
    final tint = summary == null ? c.accent : hexColor(summary.tint);

    return Column(
      children: [
        MxPushedTopBar(
          kicker: summary?.name,
          kickerColor: summary == null ? null : readableTint(tint, c.bg),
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
                : _JourneyBody(titleId: titleId, journey: j, tint: tint),
          ),
        ),
      ],
    );
  }
}

class _JourneyBody extends StatelessWidget {
  const _JourneyBody({
    required this.titleId,
    required this.journey,
    required this.tint,
  });

  final String titleId;
  final Journey journey;
  final Color tint;

  @override
  Widget build(BuildContext context) {
    final c = context.mx;
    final next = journey.next;
    final first = journey.nodes.first;
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
            children: [
              Text(
                '${journey.lessonsDone} of ${journey.lessonCount} lessons read',
                style: MxText.sub.copyWith(color: c.textMuted),
              ),
              const SizedBox(height: 4),
              Text(
                'Open any step, in any order.',
                style: MxText.sub.copyWith(color: c.textMuted),
              ),
              const SizedBox(height: 14),
              for (var i = 0; i < journey.nodes.length; i++)
                JourneyNodeTile(
                  node: journey.nodes[i],
                  tint: tint,
                  isFirst: i == 0,
                  isLast: i == journey.nodes.length - 1,
                  onTap: () =>
                      openJourneyNode(context, titleId, journey.nodes[i]),
                ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 12),
          decoration: BoxDecoration(
            color: c.surface,
            border: Border(top: BorderSide(color: c.divider)),
          ),
          child: Semantics(
            hint: next == null
                ? 'Opens lesson 1'
                : 'Opens ${next.label}: ${next.description}',
            child: TintButton(
              label: next == null ? 'Read again' : 'Continue',
              tint: tint,
              onPressed: () => openJourneyNode(context, titleId, next ?? first),
            ),
          ),
        ),
      ],
    );
  }
}

/// One step of the path: marker on the line, label and one-line description.
class JourneyNodeTile extends StatelessWidget {
  const JourneyNodeTile({
    super.key,
    required this.node,
    required this.tint,
    required this.onTap,
    this.isFirst = false,
    this.isLast = false,
  });

  final JourneyNode node;
  final Color tint;
  final VoidCallback onTap;
  final bool isFirst;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final c = context.mx;
    final current = node.state == JourneyState.current;
    final done = node.isDone;
    final quiz = node.kind != JourneyKind.lesson;
    final line = c.divider;

    final marker = Container(
      width: 36,
      height: 36,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: done ? c.accent : (current ? c.surfaceRaised : c.surface),
        border: Border.all(
          color: done ? c.accent : (current ? c.accentText : line),
          width: current ? 3 : 2,
        ),
      ),
      child: done
          ? MxIcon(MxIcons.check, size: 18, color: c.onAccent)
          : quiz
          ? MxIcon(
              MxIcons.quiz,
              size: 18,
              color: current ? c.accentText : c.textMuted,
            )
          : FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                '${node.lesson?.index ?? ''}',
                style: MxText.meta.copyWith(
                  color: current ? c.accentText : c.text,
                ),
              ),
            ),
    );

    return Semantics(
      button: true,
      selected: current,
      label: node.semanticsLabel,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(MxRadius.thumb),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                width: 44,
                child: Column(
                  children: [
                    Container(
                      width: 2,
                      height: 12,
                      color: isFirst ? null : line,
                    ),
                    marker,
                    Expanded(
                      child: Container(width: 2, color: isLast ? null : line),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 12, bottom: 18),
                  child: Container(
                    padding: current
                        ? const EdgeInsets.fromLTRB(12, 8, 12, 10)
                        : EdgeInsets.zero,
                    decoration: current
                        ? BoxDecoration(
                            color: c.surfaceRaised,
                            borderRadius: BorderRadius.circular(MxRadius.thumb),
                          )
                        : null,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              node.label,
                              style: MxText.rowTitle.copyWith(
                                color: current ? c.accentText : c.text,
                              ),
                            ),
                            if (current)
                              Text(
                                'Up next',
                                style: MxText.caption.copyWith(
                                  color: c.accentText,
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          node.description,
                          style: MxText.sub.copyWith(color: c.textMuted),
                        ),
                        if (node.result case final result?) ...[
                          const SizedBox(height: 2),
                          Text(
                            'Best: $result',
                            style: MxText.caption.copyWith(color: c.accentText),
                          ),
                        ],
                      ],
                    ),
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
