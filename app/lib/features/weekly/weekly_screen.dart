// The weekly test (docs/LEADERS_CONTRACT.md 5): what it covers, its questions
// one at a time, then the result. A finished test shows its result until the
// next one opens.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/util/haptics.dart';
import '../../core/widgets/widgets.dart';
import '../../data/models/title.dart';
import '../../data/records/record_store.dart';
import '../../data/repositories/story_repository.dart';
import '../../domain/weekly/days.dart';
import 'question_lookup.dart';
import 'question_page.dart';
import 'weekly_providers.dart';
import 'weekly_result.dart';
import 'weekly_start.dart';

class WeeklyScreen extends ConsumerStatefulWidget {
  const WeeklyScreen({super.key});

  @override
  ConsumerState<WeeklyScreen> createState() => _WeeklyScreenState();
}

class _WeeklyScreenState extends ConsumerState<WeeklyScreen> {
  var _saving = false;

  /// Finished on this visit: the result arrives with confetti.
  var _finished = false;

  void _answer(QuizQuestion q, int option) {
    if (!ref.read(weeklyRunProvider.notifier).answer(option)) return;
    MxHaptics.answer(right: option == q.correctIndex);
  }

  Future<void> _next(WeeklyRun run) async {
    final runs = ref.read(weeklyRunProvider.notifier);
    if (!run.isLast) return runs.next();
    if (_saving) return;
    setState(() => _saving = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await runs.save();
      if (mounted) setState(() => _finished = true);
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Could not save your score. Try again.')),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _retry() {
    refetchQuestions(ref);
    ref.invalidate(leadersIndexProvider);
    ref.invalidate(leaderProvider);
    ref.invalidate(recordsProvider(RecordKind.weeklyTest));
    ref.invalidate(weeklyTestProvider);
  }

  @override
  Widget build(BuildContext context) =>
      Scaffold(body: SafeArea(child: _body(context)));

  Widget _body(BuildContext context) {
    final monday = ref.watch(openWeekProvider);
    final stored = ref.watch(weeklyScoreProvider(dayKey(monday)));
    final test = ref.watch(weeklyTestProvider);
    final run = ref.watch(weeklyRunProvider);

    if (stored.value case final score?) {
      return WeeklyResult(
        monday: dayKey(monday),
        score: score,
        celebrate: _finished,
      );
    }
    // Nothing read any more ("Clear my data") also ends a started test.
    final cleared = test.hasValue && !test.isLoading && test.value == null;
    if (run != null && run.test.monday == monday && !cleared) {
      final q = run.test.questions[run.index];
      return QuestionPage(
        key: ValueKey(q.id),
        title: 'Weekly test',
        subtitle: run.test.partName(run.index),
        number: run.index + 1,
        total: run.attempt.total,
        question: q,
        lesson: run.test.lessons[q.lessonId],
        picked: run.attempt.answerAt(run.index),
        onAnswer: (option) => _answer(q, option),
        onContinue: _saving ? null : () => _next(run),
        continueLabel: run.isLast ? 'See result' : 'Continue',
      );
    }
    if (stored.hasError || (test.hasError && !test.isLoading)) {
      return _framed(ErrorState(onRetry: _retry));
    }
    // Saved, and its record is on the way.
    if (_finished || !stored.hasValue || !test.hasValue) {
      return _framed(
        const Padding(
          padding: EdgeInsets.all(20),
          child: TextSkeleton(lines: 6),
        ),
      );
    }
    if (test.value case final t?) {
      return WeeklyStart(
        test: t,
        onStart: () => ref.read(weeklyRunProvider.notifier).start(t),
      );
    }
    return _framed(
      EmptyState(
        art: const Center(child: Max(MaxPose.read, height: 140)),
        title: 'No test yet',
        body:
            'Finish a few lessons this week. '
            'The test on them opens on Sunday.',
        actionLabel: 'Go back',
        onAction: () => leavePage(context),
      ),
    );
  }

  Widget _framed(Widget child) => Column(
    children: [
      MxFocusBar(title: 'Weekly test', onClose: () => leavePage(context)),
      Expanded(child: child),
    ],
  );
}
