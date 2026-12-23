// v2 quiz flow (LESSON_FORMAT 4.3, 4.4) as widget tests on the v2 sample
// with quiz banks: mini quiz from the journey, feedback with the lesson
// link, mini result and Continue, final test with rating band, lessons to
// read again, Retake and Read again, best scores on the journey map.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:maximus/app/router.dart';
import 'package:maximus/core/widgets/widgets.dart';
import 'package:maximus/data/models/title.dart';
import 'package:maximus/data/providers.dart';
import 'package:maximus/data/repositories/quiz_repository.dart';
import 'package:maximus/features/quiz/quiz_widgets.dart';
import 'package:maximus/features/quiz/title_quizzes.dart';

import '../app_harness.dart';
import '../fakes/v2_quiz_content.dart';
import '../helpers.dart';
import 'reader_pages_flow_test.dart' show openJourney;

const _roman = 'roman-history';

Future<AppHarness> _pump(WidgetTester tester) =>
    AppHarness.pump(tester, contentSource: V2QuizDevSource());

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.tap(f);
  await AppHarness.settle(tester);
}

Future<TitleDetail> _detail(WidgetTester tester) => AppHarness.run(
  tester,
  () =>
      ProviderScope.containerOf(tester.element(find.byType(Scaffold).first))
          .read(titleDetailProvider(_roman).future),
);

/// Opens a quiz node of the journey map by its label.
Future<void> _openNode(WidgetTester tester, String label) async {
  await tester.scrollUntilVisible(
    find.text(label),
    300,
    scrollable: find.byType(Scrollable).first,
  );
  await _tap(tester, find.text(label));
}

QuizQuestion _current(WidgetTester tester, TitleDetail d) =>
    d.quiz.firstWhere((q) => find.text(q.prompt).evaluate().isNotEmpty);

Future<QuizQuestion> _answer(
  WidgetTester tester,
  TitleDetail d, {
  required bool right,
}) async {
  final q = _current(tester, d);
  final option = right ? q.correctIndex : (q.correctIndex + 1) % 4;
  await _tap(tester, find.widgetWithText(AnswerOption, q.options[option]));
  return q;
}

/// Plays [count] questions, the first [rightCount] right.
Future<List<QuizQuestion>> _play(
  WidgetTester tester,
  TitleDetail d, {
  required int count,
  required int rightCount,
}) async {
  final shown = <QuizQuestion>[];
  for (var i = 0; i < count; i++) {
    expect(find.text('${i + 1} of $count'), findsOneWidget);
    shown.add(await _answer(tester, d, right: i < rightCount));
    await _tap(tester, find.text(i == count - 1 ? 'See result' : 'Continue'));
  }
  return shown;
}

void main() {
  testWidgets('fewer than three right asks to try again', (tester) async {
    usePixel8(tester);
    final h = await _pump(tester);
    await openJourney(tester);
    await _openNode(tester, 'Quiz 1');
    final d = await _detail(tester);
    for (var i = 0; i < 5; i++) {
      await _answer(tester, d, right: i < 2);
      await _tap(tester, find.text(i == 4 ? 'See result' : 'Continue'));
    }
    expect(find.text('2 of 5'), findsOneWidget);
    expect(find.text('Wanna try again?'), findsOneWidget);
    expect(find.text('Nice work'), findsNothing);
    expect(find.text('Continue'), findsOneWidget);
    await _tap(tester, find.text('Try again'));
    expect(find.text('1 of 5'), findsOneWidget);
    await h.dispose(tester);
  });

  testWidgets('mini quiz: 5 of the pair bank, feedback, lesson link, '
      'result, Continue, best score on the map', (tester) async {
    usePixel8(tester);
    final h = await _pump(tester);
    await openJourney(tester);
    await _openNode(tester, 'Quiz 1');
    final d = await _detail(tester);
    final pair1 = {for (final q in d.miniBank(1)) q.id};

    // No timer, just the question and its count.
    expect(find.text('Quiz 1'), findsOneWidget);
    expect(find.text('1 of 5'), findsOneWidget);

    // Wrong: the right answer marked, why, and a way back to the lesson.
    final first = await _answer(tester, d, right: false);
    expect(pair1, contains(first.id));
    expect(find.text('Not quite'), findsOneWidget);
    expect(
      find.bySemanticsLabel('${first.options[first.correctIndex]}, Right'),
      findsOneWidget,
    );
    expect(find.text(first.explanation), findsOneWidget);
    final lesson = d.lesson(first.lessonId!)!;
    expect(find.text('Read it again in lesson ${lesson.index}'), findsOneWidget);

    // The link opens that lesson; Back returns to the same answer.
    await _tap(tester, find.text('Read it again in lesson ${lesson.index}'));
    expect(find.text('Lesson ${lesson.index} of 6'), findsOneWidget);
    await _tap(tester, find.bySemanticsLabel('Back'));
    expect(find.text(first.explanation), findsOneWidget);
    expect(find.text('1 of 5'), findsOneWidget);
    await _tap(tester, find.text('Continue'));

    // Right: "Correct" and no lesson link.
    final shown = [first];
    for (var i = 1; i < 5; i++) {
      expect(find.text('${i + 1} of 5'), findsOneWidget);
      shown.add(await _answer(tester, d, right: true));
      expect(find.text('Correct'), findsOneWidget);
      expect(find.textContaining('Read it again'), findsNothing);
      await _tap(tester, find.text(i == 4 ? 'See result' : 'Continue'));
    }
    // Only the pair's bank, never twice.
    expect(shown.map((q) => q.id).toSet(), hasLength(5));
    expect(pair1.containsAll(shown.map((q) => q.id)), isTrue);

    // Mini result: the score and Continue.
    expect(find.text('4 of 5'), findsOneWidget);
    expect(find.text('Quiz 1 done'), findsOneWidget);
    expect(find.byType(QuizReviewRow), findsNothing);

    final rows = await AppHarness.run(
      tester,
      h.db.select(h.db.quizResults).get,
    );
    expect(rows.single.score, 4);
    expect(rows.single.total, 5);
    // Dirty until the sync service pushes it (CONTRACTS 15.5).
    expect(rows.single.dirty, isTrue);
    expect(rows.single.missedIds, [first.id]);

    // Continue opens the next step: lesson 3 after Quiz 1.
    await _tap(tester, find.text('Continue'));
    expect(find.text('Lesson 3 of 6'), findsOneWidget);
    await _tap(tester, find.bySemanticsLabel('Back'));

    expect(find.text('Your journey'), findsOneWidget);
    expect(find.text('Best: 4 of 5'), findsOneWidget);
    await h.dispose(tester);
  });

  testWidgets('a bank of 4 gives a quiz of 4; a pair without a bank waits', (
    tester,
  ) async {
    usePixel8(tester);
    final h = await _pump(tester);
    await openJourney(tester);
    await _openNode(tester, 'Quiz 2');
    final d = await _detail(tester);
    final shown = await _play(tester, d, count: 4, rightCount: 4);
    expect(shown.map((q) => q.id).toSet(), {
      for (final q in d.miniBank(2)) q.id,
    });
    expect(find.text('4 of 4'), findsOneWidget);
    await _tap(tester, find.bySemanticsLabel('Back'));

    await _openNode(tester, 'Quiz 3');
    expect(find.text('Quiz 3 is on its way'), findsOneWidget);
    await h.dispose(tester);
  });

  testWidgets('final test: lesson order, band, lessons to read again, '
      'Read again and Retake', (tester) async {
    usePixel8(tester);
    final h = await _pump(tester);
    await openJourney(tester);
    await _openNode(tester, 'Final test');
    final d = await _detail(tester);
    expect(find.text('Final test'), findsOneWidget);

    // 9 right, the last 3 (lessons 5 and 6) missed: 75 %, Strong.
    final shown = await _play(tester, d, count: 12, rightCount: 9);
    expect(
      [for (final q in shown) d.lesson(q.lessonId!)!.index],
      [1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6],
    );
    expect(find.text('Strong'), findsOneWidget);
    expect(find.text('9 of 12 · 75%'), findsOneWidget);
    expect(find.text('A few details to look at again.'), findsOneWidget);
    expect(find.text('Read these again'), findsOneWidget);
    final l5 = d.lessons[4];
    final l6 = d.lessons[5];
    expect(find.bySemanticsLabel('Lesson 5: ${l5.heading}'), findsOneWidget);
    expect(find.bySemanticsLabel('Lesson 6: ${l6.heading}'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp(r'^Lesson [1-4]: ')), findsNothing);
    expect(find.byType(Confetti), findsNothing);

    // Read again opens the lesson and page of the first missed question;
    // Back returns here.
    await _tap(tester, find.text('Read again'));
    expect(find.text('Lesson 5 of 6'), findsOneWidget);
    expect(shown[9].page, 2);
    expect(
      tester.widget<PageView>(find.byType(PageView)).controller!.initialPage,
      shown[9].page! - 1,
    );
    await _tap(tester, find.bySemanticsLabel('Back'));
    expect(find.text('Strong'), findsOneWidget);

    // Retake starts a new final test; a perfect run is Master.
    await _tap(tester, find.text('Retake'));
    await _play(tester, d, count: 12, rightCount: 12);
    expect(find.text('Master'), findsOneWidget);
    expect(find.text('Read these again'), findsNothing);
    expect(find.byType(Confetti), findsOneWidget);

    await _tap(tester, find.bySemanticsLabel('Back'));
    expect(find.text('Your journey'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Best: Master, 12 of 12'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Best: Master, 12 of 12'), findsOneWidget);
    await h.dispose(tester);
  });

  testWidgets('reduced motion: Master shows no confetti', (tester) async {
    usePixel8(tester);
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final h = await _pump(tester);
    GoRouter.of(tester.element(find.byType(Scaffold).first))
        .push(AppRoute.quiz.location({'titleId': _roman}));
    await AppHarness.settle(tester);
    // The Quiz tab of a v2 title is the final test.
    await _play(tester, await _detail(tester), count: 12, rightCount: 12);
    expect(find.text('Master'), findsOneWidget);
    expect(find.byType(Confetti), findsNothing);
    await h.dispose(tester);
  });
}
