// Question of the day: one real quiz question from a topic the person has
// opened (or their best match), answered in a sheet. It is only for fun: no
// score is stored and the quiz does not count it as seen.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../../core/util/haptics.dart';
import '../../core/widgets/widgets.dart';
import '../../data/db/app_database.dart';
import '../../data/models/title.dart';
import '../../data/providers.dart';
import '../shared/title_visuals.dart';
import '../streak/streak.dart' show nowProvider;

/// Days since a fixed date, so each day moves on by one.
int _dayNumber(DateTime d) =>
    DateTime.utc(d.year, d.month, d.day).difference(DateTime.utc(2026)).inDays;

/// Today's question and its topic; null while loading or when no topic has
/// questions.
final questionOfTheDayProvider = Provider<(QuizQuestion, TitleSummary)?>((ref) {
  final c = ref.watch(catalogueProvider).value;
  final progress = ref.watch(progressProvider);
  if (c == null || progress.isLoading) return null;
  final day = _dayNumber(ref.watch(nowProvider));
  bool usable(TitleSummary? t) => t != null && t.quizCount > 0;
  final opened = [
    for (final id in {
      for (final r in progress.value ?? const <LessonProgressRow>[]) r.titleId,
    })
      if (usable(c.title(id))) id,
  ]..sort();
  final String id;
  if (opened.isNotEmpty) {
    id = opened[day % opened.length];
  } else {
    final best = ref
        .watch(matchProvider)
        .order
        .where((id) => usable(c.title(id)))
        .firstOrNull;
    if (best == null) return null;
    id = best;
  }
  final quiz = ref.watch(titleDetailProvider(id)).value?.quiz;
  if (quiz == null || quiz.isEmpty) return null;
  return (quiz[day % quiz.length], c.title(id)!);
});

const _band = Color(0xFF1F5E59);

class QuestionOfTheDay extends ConsumerWidget {
  const QuestionOfTheDay({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(questionOfTheDayProvider);
    if (today == null) return const SizedBox.shrink();
    final (q, title) = today;
    return Padding(
      padding: const EdgeInsets.only(top: 34, bottom: 10),
      child: ColoredBox(
        color: _band,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 26, 8, 0),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 26),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Question of the day',
                        style: MxText.section.copyWith(
                          color: MxFixed.textOnArt,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        q.prompt,
                        maxLines: 5,
                        overflow: TextOverflow.ellipsis,
                        style: MxText.body.copyWith(color: MxFixed.textOnArt),
                      ),
                      const SizedBox(height: 14),
                      MxPressable(
                        fill: MxFixed.textOnArt,
                        onPressed: () => showMxBottomSheet<void>(
                          context: context,
                          useRootNavigator: true,
                          builder: (_) =>
                              QuestionSheet(question: q, title: title),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 17,
                          ),
                          child: Text(
                            'Answer it',
                            style: MxText.buttonS.copyWith(
                              color: MxFixed.inkOnTint,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const Marky(MarkyPose.thinking, height: 168),
            ],
          ),
        ),
      ),
    );
  }
}

class QuestionSheet extends StatefulWidget {
  const QuestionSheet({super.key, required this.question, required this.title});

  final QuizQuestion question;
  final TitleSummary title;

  @override
  State<QuestionSheet> createState() => _QuestionSheetState();
}

class _QuestionSheetState extends State<QuestionSheet> {
  int? _picked;

  void _pick(int i) {
    MxHaptics.answer(right: i == widget.question.correctIndex);
    setState(() => _picked = i);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.mx;
    final q = widget.question;
    final picked = _picked;
    final right = picked == q.correctIndex;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Marky(
            picked == null
                ? MarkyPose.asking
                : right
                ? MarkyPose.happy
                : MarkyPose.nod,
            height: 130,
          ),
        ),
        const SizedBox(height: 14),
        Text(
          q.prompt,
          textAlign: TextAlign.center,
          style: MxText.cardTitle.copyWith(height: 1.25, color: c.text),
        ),
        const SizedBox(height: 20),
        for (final (i, o) in q.options.indexed) ...[
          if (i > 0) const SizedBox(height: 10),
          AnswerOption(
            label: o,
            state: picked == null
                ? AnswerState.idle
                : i == q.correctIndex
                ? AnswerState.right
                : i == picked
                ? AnswerState.wrong
                : AnswerState.idle,
            onPressed: picked == null ? () => _pick(i) : null,
          ),
        ],
        if (picked != null) ...[
          const SizedBox(height: 18),
          Text(
            q.explanation,
            style: MxText.bodyL.copyWith(color: c.text),
          ),
          const SizedBox(height: 18),
          PrimaryButton(
            label: 'Open ${widget.title.name}',
            onPressed: () {
              final nav = Navigator.of(context);
              final router = nav.context;
              nav.pop();
              openTitleSheet(router, widget.title.id);
            },
          ),
        ],
      ],
    );
  }
}
