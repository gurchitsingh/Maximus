// The reader's optional start page, the "From lesson N" link that uses it,
// and the Profile quiz tile of a v2 title (LESSON_FORMAT 4.4).
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:maximus/app/router.dart';
import 'package:maximus/core/widgets/widgets.dart';
import 'package:maximus/data/repositories/quiz_repository.dart';
import 'package:maximus/domain/quiz/quiz_scoring.dart';

import '../app_harness.dart';
import '../fakes/v2_quiz_content.dart';
import '../helpers.dart';

const _roman = 'roman-history';

Future<AppHarness> _pump(WidgetTester tester) =>
    AppHarness.pump(tester, contentSource: V2QuizDevSource());

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.tap(f);
  await AppHarness.settle(tester);
}

Future<void> _push(WidgetTester tester, String location) async {
  GoRouter.of(tester.element(find.byType(Scaffold).first)).push(location);
  await AppHarness.settle(tester);
}

Future<void> _store(
  WidgetTester tester,
  AppHarness h,
  List<String> ids,
  int right,
) async {
  final attempt = QuizAttempt(
    questionIds: ids,
    correctIndexes: List.filled(ids.length, 0),
  );
  for (var i = 0; i < ids.length; i++) {
    attempt.answer(i, i < right ? 0 : 1);
  }
  await AppHarness.run(
    tester,
    () =>
        QuizRepository(h.db)
            .saveResult(titleId: _roman, attempt: attempt, contentVersion: 1),
  );
  await AppHarness.settle(tester);
}

final _finalIds = [
  for (var l = 1; l <= 6; l++)
    for (final p in [1, 2]) '$_roman.f$l$p',
];
final _miniIds = [for (var i = 1; i <= 5; i++) '$_roman.m1$i'];

void main() {
  group('reader start page', () {
    final path = AppRoute.reader.location({
      'titleId': _roman,
      'lessonId': lessonId(1),
    });
    for (final (query, page) in [
      ('', 1),
      ('?page=1', 1),
      ('?page=2', 2),
      ('?page=9', 2),
      ('?page=0', 1),
      ('?page=-3', 1),
      ('?page=abc', 1),
    ]) {
      testWidgets('"$query" opens page $page', (tester) async {
        usePixel8(tester);
        await _pump(tester);
        await _push(tester, '$path$query');
        expect(find.bySemanticsLabel('Page $page of 2'), findsOneWidget);
      });
    }

    testWidgets('starting on page 2 counts as reaching it', (tester) async {
      usePixel8(tester);
      final h = await _pump(tester);
      await _push(tester, '$path?page=2');
      final rows = await AppHarness.run(
        tester,
        h.db.select(h.db.lessonProgress).get,
      );
      expect(rows.single.completedAt, isNotNull);
    });
  });

  testWidgets('Read it again opens the page of the proving quote', (
    tester,
  ) async {
    usePixel8(tester);
    await _pump(tester);
    await _push(
      tester,
      AppRoute.journeyQuiz.location({'titleId': _roman, 'quiz': 'final'}),
    );
    // The final test is in lesson order: lesson 1 page 1, then page 2.
    for (final page in [1, 2]) {
      expect(find.text('Prompt $_roman.f1$page?'), findsOneWidget);
      await _tap(
        tester,
        find.widgetWithText(AnswerOption, 'Wrong A $_roman.f1$page'),
      );
      await _tap(tester, find.text('Read it again in lesson 1'));
      expect(find.bySemanticsLabel('Page $page of 2'), findsOneWidget);
      await _tap(tester, find.bySemanticsLabel('Back'));
      await _tap(tester, find.text('Continue'));
    }
  });

  group('Profile quiz tile, v2 title', () {
    testWidgets('shows the band of the final test', (tester) async {
      usePixel8(tester);
      final h = await _pump(tester);
      await _tap(tester, find.text('Profile'));
      await _store(tester, h, _finalIds, 9);
      expect(find.text('Strong, 9 of 12', skipOffstage: false), findsOneWidget);
      expect(find.text('9/12', skipOffstage: false), findsNothing);
    });

    testWidgets('keeps the best final attempt', (tester) async {
      usePixel8(tester);
      final h = await _pump(tester);
      await _tap(tester, find.text('Profile'));
      await _store(tester, h, _finalIds, 11);
      await _store(tester, h, _finalIds, 6);
      expect(
        find.text('Master, 11 of 12', skipOffstage: false),
        findsOneWidget,
      );
      expect(find.byType(ScoreTile, skipOffstage: false), findsOneWidget);
    });

    testWidgets('a mini quiz does not stand in for the final test', (
      tester,
    ) async {
      usePixel8(tester);
      final h = await _pump(tester);
      await _tap(tester, find.text('Profile'));
      await _store(tester, h, _miniIds, 5);
      expect(find.byType(ScoreTile, skipOffstage: false), findsNothing);
      expect(find.text('Your quiz scores', skipOffstage: false), findsNothing);

      // With both stored, the final test wins even with a lower ratio.
      await _store(tester, h, _finalIds, 6);
      await _store(tester, h, _miniIds, 5);
      expect(
        find.text('Getting there, 6 of 12', skipOffstage: false),
        findsOneWidget,
      );
      expect(find.text('5/5', skipOffstage: false), findsNothing);
    });
  });
}
