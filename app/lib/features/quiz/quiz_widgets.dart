// Pieces shared by the quiz question and result screens.
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../../core/widgets/widgets.dart';
import '../../data/models/title.dart';
import '../../data/providers.dart';

/// Topic header with the subtitle "Quiz" (DESIGN_SPEC 7.9).
class QuizTopBar extends ConsumerWidget {
  const QuizTopBar({super.key, required this.titleId, this.title = 'Quiz'});

  final String titleId;

  /// "Quiz" (v1), "Quiz 2" or "Final test".
  final String title;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(catalogueProvider).value?.title(titleId);
    return MxFocusBar(
      title: title,
      subtitle: t?.name,
      onClose: () => context.pop(),
    );
  }
}

/// Answer bounce (DESIGN_SPEC 6): the picked option hops up, and a wrong one
/// then nudges 6 dp sideways. Options that are neither picked nor right dim,
/// so the eye goes to the answer. Reduced motion fades instead of moving.
class AnswerMotion extends StatefulWidget {
  const AnswerMotion({
    super.key,
    required this.state,
    required this.picked,
    this.dimmed = false,
    required this.child,
  });

  final AnswerState state;

  /// Only the option the user tapped moves.
  final bool picked;

  /// Answered, and neither the pick nor the right answer.
  final bool dimmed;
  final Widget child;

  @override
  State<AnswerMotion> createState() => _AnswerMotionState();
}

class _AnswerMotionState extends State<AnswerMotion>
    with SingleTickerProviderStateMixin {
  static const _nudge = Duration(milliseconds: 240);
  late final _c = AnimationController(vsync: this, duration: MxMotion.hop);

  @override
  void didUpdateWidget(AnswerMotion old) {
    super.didUpdateWidget(old);
    if (old.state == AnswerState.idle &&
        widget.state != AnswerState.idle &&
        widget.picked) {
      _c.duration = widget.state == AnswerState.right
          ? MxMotion.hop
          : MxMotion.hop + _nudge;
      _c.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduced = MxMotion.reduced(context);
    return AnimatedBuilder(
      animation: _c,
      child: AnimatedOpacity(
        opacity: widget.dimmed ? MxMotion.dimmed : 1,
        duration: reduced ? Duration.zero : MxMotion.fade,
        child: widget.child,
      ),
      builder: (_, child) {
        final moving = _c.isAnimating;
        final t = _c.value;
        final offset = !moving || reduced
            ? Offset.zero
            : widget.state == AnswerState.right
            ? Offset(0, SelectionHop.offsetAt(t))
            : t < 0.5
            ? Offset(0, SelectionHop.offsetAt(t * 2))
            : Offset(12 * math.sin(4 * math.pi * t) * (1 - t), 0);
        // One widget shape in every state, so the option keeps its ink.
        return Opacity(
          opacity: moving && reduced ? 0.5 + 0.5 * t : 1,
          child: Transform.translate(offset: offset, child: child),
        );
      },
    );
  }
}

/// Result row (DESIGN_SPEC 9.3.10): tick or cross, the question, and the
/// correct answer at the end for a missed one.
class QuizReviewRow extends StatelessWidget {
  const QuizReviewRow({
    super.key,
    required this.question,
    required this.missed,
  });

  final QuizQuestion question;
  final bool missed;

  @override
  Widget build(BuildContext context) {
    final c = context.mx;
    final answer = question.options[question.correctIndex];
    return Semantics(
      container: true,
      label: missed
          ? 'Missed: ${question.prompt} Answer: $answer'
          : 'Right: ${question.prompt}',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: BorderRadius.circular(MxRadius.thumb),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            MxIcon(
              missed ? MxIcons.x : MxIcons.check,
              size: 20,
              color: missed ? c.error : c.success,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text.rich(
                TextSpan(
                  text: question.prompt,
                  children: [
                    if (missed)
                      TextSpan(
                        text: ' $answer',
                        style: TextStyle(
                          color: c.success,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                  ],
                ),
                style: MxText.hint.copyWith(color: c.text),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// What Max says once a question is answered: the verdict, then why.
/// Announced to screen readers as it appears.
class AnswerFeedback extends StatelessWidget {
  const AnswerFeedback({super.key, required this.question, required this.right});

  final QuizQuestion question;
  final bool right;

  @override
  Widget build(BuildContext context) {
    final c = context.mx;
    return Semantics(
      liveRegion: true,
      container: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            right ? 'Correct' : 'Not quite',
            style: MxText.segment.copyWith(
              height: 1.4,
              color: right ? c.success : c.error,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            question.explanation,
            style: MxText.bodyL.copyWith(
              fontWeight: FontWeight.w500,
              color: c.text,
            ),
          ),
        ],
      ),
    );
  }
}
