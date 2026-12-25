// An idea comes back: one question missed before, then back to where the
// person was (docs/LEADERS_CONTRACT.md 5).
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/util/haptics.dart';
import '../../core/widgets/widgets.dart';
import '../../domain/weekly/recall.dart';
import '../streak/streak.dart' show nowProvider;
import '../weekly/question_lookup.dart';
import '../weekly/question_page.dart';
import 'recall_providers.dart';

class RecallScreen extends ConsumerStatefulWidget {
  const RecallScreen({super.key});

  @override
  ConsumerState<RecallScreen> createState() => _RecallScreenState();
}

class _RecallScreenState extends ConsumerState<RecallScreen> {
  static const _title = 'Do you remember?';

  /// Held from the first look: once answered, it is no longer the one due.
  DueIdea? _idea;
  int? _picked;

  Future<void> _answer(DueIdea idea, int option) async {
    if (_picked != null) return;
    final right = option == idea.found.question.correctIndex;
    setState(() => _picked = option);
    MxHaptics.answer(right: right);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await saveRecall(ref, idea, right: right);
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Could not save your answer. It will come back.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) =>
      Scaffold(body: SafeArea(child: _body(context)));

  Widget _body(BuildContext context) {
    final due = ref.watch(dueIdeaProvider);
    // Not from a value about to be replaced.
    if (_idea == null && !due.isLoading) _idea = due.value;
    if (_idea case final idea?) {
      final q = idea.found.question;
      return QuestionPage(
        key: ValueKey(q.id),
        title: _title,
        // Without a finished lesson there is no day to name.
        subtitle: switch (idea.readAt) {
          final at? => readAgo(at, ref.watch(nowProvider)),
          null => idea.found.title.name,
        },
        number: 1,
        total: 1,
        question: q,
        lesson: idea.found.lesson,
        picked: _picked,
        onAnswer: (option) => _answer(idea, option),
        onContinue: () => leavePage(context),
      );
    }
    return Column(
      children: [
        MxFocusBar(title: _title, onClose: () => leavePage(context)),
        Expanded(
          child: due.isLoading
              ? const Padding(
                  padding: EdgeInsets.all(20),
                  child: TextSkeleton(lines: 6),
                )
              : due.hasError
              ? ErrorState(
                  onRetry: () {
                    refetchQuestions(ref);
                    ref.invalidate(dueIdeaProvider);
                  },
                )
              : EmptyState(
                  art: const Center(child: Max(MaxPose.read, height: 140)),
                  title: 'Nothing to remember today',
                  body: 'A question you miss comes back here after a few days.',
                  actionLabel: 'Go back',
                  onAction: () => leavePage(context),
                ),
        ),
      ],
    );
  }
}
