// Quiz question (DESIGN_SPEC 9.3.7 to 9.3.9, CONTRACTS 7.1): one question per
// screen, instant feedback, one answer each, graded on the device. No timer,
// lives or streaks. Leaving mid-way abandons the attempt: no result is
// stored, but answered questions stay seen.
//
// A v1 title has one quiz: 6 random questions. A v2 title (LESSON_FORMAT 4)
// has a mini quiz per lesson pair ([quiz] "1", "2" ...) and the final test
// ([quiz] "final", also the Quiz tab).
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/router.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../../core/util/haptics.dart';
import '../../core/widgets/widgets.dart';
import '../../data/models/title.dart';
import '../../data/providers.dart';
import '../../domain/quiz/quiz_picker.dart';
import '../../domain/quiz/quiz_scoring.dart';
import '../../domain/quiz/quiz_sets.dart';
import '../shared/title_visuals.dart';
import 'quiz_providers.dart';
import 'quiz_widgets.dart';
import 'title_quizzes.dart';

class QuizScreen extends ConsumerStatefulWidget {
  const QuizScreen({super.key, required this.titleId, this.quiz});

  final String titleId;

  /// A mini quiz key ("1") or [finalQuizKey]. Null: the Quiz tab (v1: the
  /// random quiz, v2: the final test).
  final String? quiz;

  @override
  ConsumerState<QuizScreen> createState() => _QuizScreenState();
}

class _QuizScreenState extends ConsumerState<QuizScreen> {
  final _explanationKey = GlobalKey();
  TitleDetail? _detail;
  List<QuizQuestion> _questions = const [];
  QuizAttempt? _attempt;
  var _index = 0;
  var _failed = false;
  var _saving = false;

  /// Seen marks are written in answer order; "See result" waits for them so
  /// the next pick never reuses a question just answered.
  Future<void> _seenWrites = Future.value();

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    try {
      final d = await ref.read(titleDetailProvider(widget.titleId).future);
      if (!mounted) return;
      final questions = await _pick(d);
      if (!mounted) return;
      if (questions.isEmpty) {
        setState(() => _detail = d);
        return;
      }
      setState(() {
        _detail = d;
        _questions = questions;
        _attempt = QuizAttempt(
          questionIds: [for (final q in questions) q.id],
          correctIndexes: [for (final q in questions) q.correctIndex],
        );
      });
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  /// The questions of this attempt; empty when the quiz has none yet.
  Future<List<QuizQuestion>> _pick(TitleDetail d) async {
    final repo = ref.read(quizRepositoryProvider);
    final random = ref.read(quizRandomProvider);
    if (!d.hasQuizSets) {
      if (d.quiz.length < quizLength) return const [];
      return repo.startAttempt(d, random);
    }
    final key = _key;
    if (key == finalQuizKey) {
      final byId = {for (final q in d.finalBank) q.id: q};
      return [
        for (final id in pickFinal(bank: d.finalSetQuestions, random: random))
          byId[id]!,
      ];
    }
    final pair = pairOfKey(key);
    if (pair == null || pair > d.pairCount) return const [];
    return repo.startMini(d.miniBank(pair), random);
  }

  String get _key => widget.quiz ?? finalQuizKey;

  /// The top bar title: "Quiz" for a v1 title, else "Quiz 2" or
  /// "Final test".
  String get _title {
    final d = _detail;
    if (d == null) return widget.quiz == null ? 'Quiz' : quizName(_key);
    return d.hasQuizSets ? quizName(_key) : 'Quiz';
  }

  /// "From lesson N": the reader on top of the quiz, so Back returns to
  /// this question.
  void _openLesson(Lesson l, int? page) {
    final path = AppRoute.reader.location({
      'titleId': widget.titleId,
      'lessonId': l.id,
    });
    context.push(page == null ? path : '$path?page=$page');
  }

  void _retry() {
    setState(() => _failed = false);
    ref.invalidate(titleDetailProvider(widget.titleId));
    _start();
  }

  void _answer(int option) {
    if (!_attempt!.answer(_index, option)) return;
    final question = _questions[_index];
    MxHaptics.answer(right: option == question.correctIndex);
    final repo = ref.read(quizRepositoryProvider);
    // A lost seen mark only means this question may come up again.
    _seenWrites = _seenWrites
        .then((_) => repo.markSeen(question))
        .catchError((Object _) {});
    setState(() {});
    // The explanation can land below the fold at large font sizes.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _explanationKey.currentContext;
      if (target == null || !target.mounted) return;
      Scrollable.ensureVisible(
        target,
        duration: MxMotion.reduced(target)
            ? Duration.zero
            : const Duration(milliseconds: 200),
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      );
    });
  }

  Future<void> _next() async {
    if (_index < _questions.length - 1) {
      setState(() => _index++);
      return;
    }
    if (_saving) return;
    setState(() => _saving = true);
    final router = GoRouter.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await _seenWrites;
      final id = await ref
          .read(quizRepositoryProvider)
          .saveResult(
            titleId: widget.titleId,
            attempt: _attempt!,
            contentVersion: _detail!.summary.contentVersion,
          );
      if (!mounted) return;
      final path = AppRoute.quizResult.location({'titleId': widget.titleId});
      router.pushReplacement('$path?attempt=$id');
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      messenger.showSnackBar(
        const SnackBar(content: Text('Could not save your score. Try again.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        QuizTopBar(titleId: widget.titleId, title: _title),
        Expanded(child: _body(context)),
      ],
    );
  }

  Widget _body(BuildContext context) {
    if (_failed) {
      return Center(
        child: ErrorState(
          title: 'Not available offline',
          body: 'This title needs a connection the first time.',
          offline: true,
          onRetry: _retry,
        ),
      );
    }
    final detail = _detail;
    if (detail == null) {
      return const Padding(
        padding: EdgeInsets.all(20),
        child: TextSkeleton(lines: 6),
      );
    }
    final attempt = _attempt;
    if (attempt == null && detail.hasQuizSets) {
      final name = quizName(_key);
      return Center(
        child: SingleChildScrollView(
          child: EmptyState(
            art: ColoredBox(
              color: context.mx.surfaceRaised,
              child: Center(
                child: MxIcon(
                  MxIcons.quiz,
                  size: 56,
                  color: context.mx.accentText,
                ),
              ),
            ),
            title: '$name is on its way',
            body: _key == finalQuizKey
                ? 'The final test for this title is being written. '
                      'Keep reading, it will appear here.'
                : 'This quick check is being written. '
                      'Keep reading, it will appear here.',
            actionLabel: 'Back to your journey',
            onAction: () => context.pop(),
          ),
        ),
      );
    }
    if (attempt == null) {
      return Center(
        child: EmptyState(
          art: TitleArt(data: titleArt(detail.summary, detail.image)),
          title: 'No quiz yet',
          body: 'This title does not have enough questions yet.',
          actionLabel: 'Go back',
          onAction: () => context.pop(),
        ),
      );
    }
    return _question(context, attempt);
  }

  Widget _question(BuildContext context, QuizAttempt attempt) {
    final c = context.mx;
    final q = _questions[_index];
    final picked = attempt.answerAt(_index);
    final answered = picked != null;
    final isLast = _index == _questions.length - 1;
    final filled = (_index + (answered ? 1 : 0)) / _questions.length;
    final lessonId = q.lessonId;
    final lesson = lessonId == null ? null : _detail?.lesson(lessonId);

    AnswerState stateOf(int option) {
      if (!answered) return AnswerState.idle;
      if (option == q.correctIndex) return AnswerState.right;
      return option == picked ? AnswerState.wrong : AnswerState.idle;
    }

    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            // A fresh scroll position for every question.
            key: ValueKey(q.id),
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(child: MxProgressBar(value: filled, quiz: true)),
                    const SizedBox(width: 12),
                    Text(
                      '${_index + 1} of ${_questions.length}',
                      style: MxText.buttonS.copyWith(color: c.textMuted),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                SpeechBubble(
                  child: Semantics(
                    header: true,
                    child: Text(
                      q.prompt,
                      textAlign: TextAlign.center,
                      style: MxText.cardTitle.copyWith(
                        height: 1.3,
                        color: c.text,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Center(
                  child: Marky(
                    !answered
                        ? MarkyPose.asking
                        : picked == q.correctIndex
                        ? MarkyPose.happy
                        : MarkyPose.worried,
                    // Leaves the answers in view on a short phone.
                    height: MediaQuery.sizeOf(context).height < 760 ? 84 : 128,
                  ),
                ),
                const SizedBox(height: 4),
                for (var i = 0; i < q.options.length; i++) ...[
                  if (i > 0) const SizedBox(height: 10),
                  AnswerMotion(
                    key: ValueKey('${q.id}:$i'),
                    state: stateOf(i),
                    picked: picked == i,
                    dimmed: answered && picked != i && i != q.correctIndex,
                    child: AnswerOption(
                      label: q.options[i],
                      state: stateOf(i),
                      onPressed: answered ? null : () => _answer(i),
                    ),
                  ),
                ],
                if (answered) ...[
                  const SizedBox(height: 14),
                  AnswerFeedback(
                    key: _explanationKey,
                    question: q,
                    right: picked == q.correctIndex,
                    lessonIndex: lesson?.index,
                    onOpenLesson: lesson == null
                        ? null
                        : () => _openLesson(lesson, q.page),
                  ),
                ],
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
          child: PrimaryButton(
            label: isLast ? 'See result' : 'Next',
            onPressed: answered && !_saving ? _next : null,
          ),
        ),
      ],
    );
  }
}
