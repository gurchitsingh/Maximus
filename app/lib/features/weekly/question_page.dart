// One question with Max: he asks, then says if it was right and why. The
// weekly test and an idea that comes back both use it. The look is the
// quiz's (features/quiz).
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/router.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../../core/widgets/widgets.dart';
import '../../data/models/title.dart';
import '../quiz/quiz_widgets.dart';

/// Leaves a page opened from Home; Home itself when it was opened directly.
void leavePage(BuildContext context) =>
    context.canPop() ? context.pop() : context.go(AppRoute.home.path);

void openLesson(BuildContext context, Lesson l, int? page) {
  final path = AppRoute.reader.location({
    'titleId': l.titleId,
    'lessonId': l.id,
  });
  context.push(page == null ? path : '$path?page=$page');
}

/// Give it a key per question, so each starts fresh at the top.
class QuestionPage extends StatefulWidget {
  const QuestionPage({
    super.key,
    required this.title,
    this.subtitle,
    required this.number,
    required this.total,
    required this.question,
    this.lesson,
    required this.picked,
    required this.onAnswer,
    required this.onContinue,
    this.continueLabel = 'Continue',
  });

  final String title;
  final String? subtitle;

  /// 1-based.
  final int number;
  final int total;
  final QuizQuestion question;

  /// Where the answer is, for "Read it again".
  final Lesson? lesson;

  /// Null until answered.
  final int? picked;
  final ValueChanged<int> onAnswer;

  /// Null while saving.
  final VoidCallback? onContinue;
  final String continueLabel;

  @override
  State<QuestionPage> createState() => _QuestionPageState();
}

class _QuestionPageState extends State<QuestionPage> {
  final _scroll = ScrollController();

  @override
  void didUpdateWidget(QuestionPage old) {
    super.didUpdateWidget(old);
    // Max's answer takes the question's place at the top.
    if (old.picked == null && widget.picked != null && _scroll.hasClients) {
      _scroll.jumpTo(0);
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.mx;
    final QuestionPage(
      :title,
      :subtitle,
      :number,
      :total,
      question: q,
      :lesson,
      :picked,
      :onAnswer,
      :onContinue,
      :continueLabel,
    ) = widget;
    final answered = picked != null;
    final right = picked == q.correctIndex;

    AnswerState stateOf(int option) {
      if (!answered) return AnswerState.idle;
      if (option == q.correctIndex) return AnswerState.right;
      return option == picked ? AnswerState.wrong : AnswerState.idle;
    }

    return Column(
      children: [
        MxFocusBar(
          title: title,
          subtitle: subtitle,
          onClose: () => leavePage(context),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
          child: Row(
            children: [
              Expanded(
                child: MxProgressBar(
                  value: number / total,
                  from: (number - 1) / total,
                  quiz: true,
                ),
              ),
              const SizedBox(width: 12),
              Text(
                '$number of $total',
                style: MxText.sub.copyWith(color: c.textMuted),
              ),
            ],
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            controller: _scroll,
            padding: const EdgeInsets.fromLTRB(20, 26, 20, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                MaxSays(
                  !answered
                      ? MaxPose.think
                      : right
                      ? MaxPose.cheer
                      : MaxPose.surprised,
                  child: answered
                      ? AnswerFeedback(question: q, right: right)
                      : Semantics(
                          header: true,
                          child: Text(
                            q.prompt,
                            style: MxText.rowTitleL.copyWith(
                              fontSize: 18,
                              height: 1.38,
                              fontWeight: FontWeight.w600,
                              color: c.text,
                            ),
                          ),
                        ),
                ),
                const SizedBox(height: 26),
                for (var i = 0; i < q.options.length; i++) ...[
                  if (i > 0) const SizedBox(height: 10),
                  // Dealt out one after the other.
                  Enter(
                    order: i,
                    child: AnswerMotion(
                      state: stateOf(i),
                      picked: picked == i,
                      dimmed: answered && picked != i && i != q.correctIndex,
                      child: AnswerOption(
                        label: q.options[i],
                        state: stateOf(i),
                        onPressed: answered ? null : () => onAnswer(i),
                      ),
                    ),
                  ),
                ],
                if (answered && !right)
                  if (lesson case final l?) ...[
                    const SizedBox(height: 10),
                    Center(
                      child: MxTextButton(
                        label: 'Read it again in lesson ${l.index}',
                        style: MxTextButtonStyle.plain,
                        onPressed: () => openLesson(context, l, q.page),
                      ),
                    ),
                  ],
              ],
            ),
          ),
        ),
        if (answered)
          Enter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              child: PrimaryButton(label: continueLabel, onPressed: onContinue),
            ),
          ),
      ],
    );
  }
}
