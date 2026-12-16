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
import '../../data/db/app_database.dart';
import '../../data/providers.dart';
import '../quiz/quiz_providers.dart' show quizResultsProvider;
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
  return detail.whenData(
    (d) => buildJourney(
      lessons: d.lessons,
      readLessonIds: {
        for (final r in rows)
          if (r.titleId == titleId && r.completedAt != null) r.lessonId,
      },
      doneQuizzes: doneQuizzes(d, results),
    ),
  );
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
            loading: () => const Padding(
              padding: EdgeInsets.all(20),
              child: TextSkeleton(lines: 8),
            ),
            error: (_, _) => ErrorState(
              title: 'Not available offline',
              body: 'Connect to the internet to open this topic.',
              offline: true,
              onRetry: () => ref.invalidate(titleDetailProvider(titleId)),
            ),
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
          : Text(
              '${node.lesson?.index ?? ''}',
              style: MxText.meta.copyWith(
                color: current ? c.accentText : c.text,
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

/// Placeholder for a mini quiz or the final test until the quiz flow for
/// v2 titles lands (another session).
class JourneyQuizScreen extends ConsumerWidget {
  const JourneyQuizScreen({
    super.key,
    required this.titleId,
    required this.quiz,
  });

  final String titleId;

  /// A pair number ("1") or "final".
  final String quiz;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.mx;
    final summary = ref.watch(catalogueProvider).value?.title(titleId);
    final isFinal = quiz == finalQuizKey;
    final name = isFinal ? 'Final test' : 'Quiz $quiz';
    return Column(
      children: [
        MxPushedTopBar(
          kicker: summary?.name,
          kickerColor: summary == null
              ? null
              : readableTint(hexColor(summary.tint), c.bg),
          title: name,
          onBack: () => context.pop(),
        ),
        Expanded(
          child: Center(
            child: SingleChildScrollView(
              child: EmptyState(
                art: ColoredBox(
                  color: c.surfaceRaised,
                  child: Center(
                    child: MxIcon(MxIcons.quiz, size: 56, color: c.accentText),
                  ),
                ),
                title: '$name is on its way',
                body: isFinal
                    ? 'The final test for this title is being written. '
                          'Keep reading, it will appear here.'
                    : 'This quick check is being written. '
                          'Keep reading, it will appear here.',
                actionLabel: 'Back to your journey',
                onAction: () => context.pop(),
              ),
            ),
          ),
        ),
      ],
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
