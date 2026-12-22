// 2-page reader, journey map, empty quiz node and finish screen (FLOW 4 and 5,
// LESSON_FORMAT_RULES 2, 4, 11) on a v2 copy of the roman-history sample.
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:maximus/core/theme/typography.dart';
import 'package:maximus/core/widgets/widgets.dart' show TintButton;
import 'package:maximus/features/ideas/idea_card.dart';
import 'package:maximus/data/db/app_database.dart';
import 'package:maximus/features/reader/lesson_body.dart';
import 'package:maximus/features/reader/lesson_page.dart';

import '../app_harness.dart';
import '../fakes/v2_content.dart';
import '../helpers.dart';
import 's6_flow_test.dart' show tapAndSettle;

Future<AppHarness> pumpV2(WidgetTester tester, {AppDatabase? db}) =>
    AppHarness.pump(tester, contentSource: V2DevSource(), db: db);

Future<void> openJourney(WidgetTester tester) async {
  await tapAndSettle(tester, find.text('Explore'));
  final poster = find.bySemanticsLabel(RegExp('^ROMAN HISTORY'));
  // Large text pushes the poster rows further down the page.
  for (var i = 0; i < 5 && poster.evaluate().isEmpty; i++) {
    await tester.dragFrom(const Offset(200, 600), const Offset(0, -300));
    await AppHarness.settle(tester);
  }
  await tapAndSettle(tester, poster.first);
  // Start, or Continue once a lesson is read: both open the map.
  await tapAndSettle(tester, find.byType(TintButton).last);
  expect(find.text('Your journey'), findsOneWidget);
}

Future<Set<String>> completed(WidgetTester tester, AppHarness h) async => {
  for (final r in await AppHarness.run(
    tester,
    h.db.select(h.db.lessonProgress).get,
  ))
    if (r.completedAt != null) r.lessonId,
};

Future<void> swipeToNextPage(WidgetTester tester) async {
  await tester.drag(find.byType(PageView), const Offset(-400, 0));
  await AppHarness.settle(tester);
}

void main() {
  testWidgets('journey map: path, states, Continue opens lesson 1', (
    tester,
  ) async {
    usePixel8(tester);
    final semantics = tester.ensureSemantics();
    await pumpV2(tester);
    await openJourney(tester);

    expect(find.text('0 of 6 lessons read'), findsOneWidget);
    for (final label in ['Lesson 1', 'Lesson 2', 'Quiz 1', 'Lesson 3']) {
      expect(find.text(label), findsOneWidget);
    }
    expect(find.text('Quick check on lessons 1 and 2'), findsOneWidget);
    expect(
      find.bySemanticsLabel('Lesson 1: A village on seven hills, up next'),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel(
        'Quiz 1: Quick check on lessons 1 and 2, '
        'not done yet',
      ),
      findsOneWidget,
    );
    await tester.scrollUntilVisible(
      find.text('Final test'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Final test'), findsOneWidget);

    await tapAndSettle(tester, find.text('Continue'));
    expect(find.text('Lesson 1 of 6'), findsOneWidget);
    expect(find.bySemanticsLabel('Page 1 of 2'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('never locked: a later lesson opens from the map', (
    tester,
  ) async {
    usePixel8(tester);
    await pumpV2(tester);
    await openJourney(tester);
    await tapAndSettle(tester, find.bySemanticsLabel(RegExp(r'^Lesson 4: ')));
    expect(find.text('Lesson 4 of 6'), findsOneWidget);
    // Back returns to the map.
    await tapAndSettle(tester, find.bySemanticsLabel('Back'));
    expect(find.text('Your journey'), findsOneWidget);
  });

  testWidgets('reader: 2 pages, cards, image only where its file exists, '
      'read when page 2 is reached', (tester) async {
    usePixel8(tester);
    final h = await pumpV2(tester);
    await openJourney(tester);
    await tapAndSettle(tester, find.text('Continue'));

    // Page 1: image with its credit, the context card, no key card.
    expect(find.byType(LessonImage), findsOneWidget);
    expect(find.text('SAMPLE placeholder · Public domain'), findsOneWidget);
    expect(find.text(v2P1Para1), findsOneWidget);
    expect(find.text('Behind the story'), findsOneWidget);
    expect(find.text(v2Context), findsOneWidget);
    expect(find.text('Key point'), findsNothing);
    expect(await completed(tester, h), isEmpty);

    await swipeToNextPage(tester);
    expect(find.bySemanticsLabel('Page 2 of 2'), findsOneWidget);
    expect(find.text(v2P2Para), findsOneWidget);
    expect(find.text('Key point'), findsOneWidget);
    expect(find.text(v2Key), findsOneWidget);
    // The page 2 image is a brief with no file yet: nothing is drawn, and
    // the text is the first thing on the page (no gap).
    expect(find.byType(LessonImage), findsNothing);
    final page2 = find.byType(LessonPageContent).last;
    final top = tester.getTopLeft(find.byType(PageView)).dy;
    final first = find.descendant(of: page2, matching: find.text(v2P2Para));
    expect(tester.getTopLeft(first).dy - top, lessThan(12));
    expect(find.textContaining('Text adapted from'), findsWidgets);
    expect(await completed(tester, h), {'roman-history.l01'});

    // The page buttons work without a swipe.
    await tapAndSettle(tester, find.bySemanticsLabel('Previous page'));
    expect(find.bySemanticsLabel('Page 1 of 2'), findsOneWidget);
  });

  testWidgets('Next shows the idea card, then Well done, then lesson 2', (
    tester,
  ) async {
    usePixel8(tester);
    await pumpV2(tester);
    await openJourney(tester);
    await tapAndSettle(tester, find.text('Continue'));
    await swipeToNextPage(tester);
    await tapAndSettle(tester, find.bySemanticsLabel('Next lesson'));
    expect(find.byType(IdeaCard), findsOneWidget);
    expect(find.text(v2Key), findsNothing);
    await tapAndSettle(tester, find.text('Turn it over'));
    expect(find.text(v2Key), findsOneWidget);
    await tapAndSettle(tester, find.text('Continue'));
    expect(find.text('Well done!'), findsOneWidget);
    // No quiz straight after lesson 1.
    expect(find.text("Let's practise"), findsNothing);
    await tapAndSettle(tester, find.text('Next lesson'));
    expect(find.text('Lesson 2 of 6'), findsOneWidget);
  });

  testWidgets('closing the idea card stays on the lesson', (tester) async {
    usePixel8(tester);
    await pumpV2(tester);
    await openJourney(tester);
    await tapAndSettle(tester, find.text('Continue'));
    await swipeToNextPage(tester);
    await tapAndSettle(tester, find.bySemanticsLabel('Next lesson'));
    await tapAndSettle(tester, find.bySemanticsLabel('Close'));
    expect(find.byType(IdeaCard), findsNothing);
    expect(find.text('Lesson 1 of 6'), findsOneWidget);
  });

  testWidgets('read aloud: page text then its block, in order', (tester) async {
    usePixel8(tester);
    final h = await pumpV2(tester);
    await openJourney(tester);
    await tapAndSettle(tester, find.text('Continue'));
    await tapAndSettle(tester, find.bySemanticsLabel('Listen to this lesson'));
    final s = h.tts.spoken.single;
    final order = [
      'A village on seven hills.',
      v2P1Para1,
      'Behind the story. $v2Context',
      v2P2Para,
      'Key point. $v2Key',
    ].map(s.indexOf).toList();
    expect(order.every((i) => i >= 0), isTrue, reason: s);
    expect([...order]..sort(), order);
  });

  testWidgets('body text follows the text size setting', (tester) async {
    usePixel8(tester);
    final db = AppDatabase(NativeDatabase.memory());
    await AppHarness.run(
      tester,
      () => db
          .into(db.settings)
          .insertOnConflictUpdate(
            SettingsCompanion.insert(
              key: 'text_size',
              value: 'large',
              dirty: const Value(false),
            ),
          ),
    );
    await pumpV2(tester, db: db);
    await openJourney(tester);
    await tapAndSettle(tester, find.text('Continue'));
    final body = tester.widget<Text>(find.text(v2P1Para1));
    expect(body.style!.fontSize, MxTextSize.large.readerSize);
    final card = tester.widget<Text>(find.text(v2Context));
    expect(card.style!.fontSize, MxTextSize.large.readerSize);
  });

  testWidgets('old single-body lessons render as one page', (tester) async {
    usePixel8(tester);
    await AppHarness.pump(tester);
    await openJourney(tester);
    await tapAndSettle(tester, find.text('Continue'));
    expect(find.text('Lesson 1 of 6'), findsOneWidget);
    expect(find.byType(PageView), findsNothing);
    expect(find.textContaining('Page 1 of'), findsNothing);
    expect(find.byType(LessonBody), findsOneWidget);
  });

  testWidgets('single-page lesson: read only once scrolled to the bottom', (
    tester,
  ) async {
    usePixel8(tester);
    final h = await AppHarness.pump(tester);
    await openJourney(tester);
    // Short screen: the lesson cannot fit without scrolling.
    tester.view.physicalSize = const Size(1080, 1600);
    await AppHarness.settle(tester);
    await tapAndSettle(tester, find.text('Continue'));
    expect(await completed(tester, h), isEmpty);

    await tapAndSettle(tester, find.bySemanticsLabel('Next lesson'));
    expect(find.text('Lesson 2 of 6'), findsOneWidget);
    expect(await completed(tester, h), isEmpty);

    await tester.fling(
      find.byType(SingleChildScrollView).last,
      const Offset(0, -3000),
      5000,
    );
    await AppHarness.settle(tester);
    expect(await completed(tester, h), {'roman-history.l02'});
  });

  testWidgets('single-page lesson that fits the screen counts as read', (
    tester,
  ) async {
    usePixel8(tester);
    tester.view.physicalSize = const Size(1080, 12000);
    final h = await AppHarness.pump(tester);
    await openJourney(tester);
    await tapAndSettle(tester, find.text('Continue'));
    expect(await completed(tester, h), {'roman-history.l01'});
  });

  testWidgets(
    'a quiz node without a bank yet says so, back returns to the map',
    (tester) async {
      usePixel8(tester);
      await pumpV2(tester);
      await openJourney(tester);
      await tapAndSettle(tester, find.text('Quiz 1'));
      expect(find.text('Quiz 1 is on its way'), findsOneWidget);
      await tapAndSettle(tester, find.text('Back to your journey'));
      expect(find.text('Your journey'), findsOneWidget);
    },
  );

  testWidgets('Continue after lessons 1 and 2 goes to Quiz 1', (tester) async {
    usePixel8(tester);
    final h = await pumpV2(tester);
    for (var i = 1; i <= 2; i++) {
      await AppHarness.run(
        tester,
        () => h.db.userStateDao.completeLesson(
          titleId: 'roman-history',
          lessonId: 'roman-history.l0$i',
          lessonIndex: i,
        ),
      );
    }
    await openJourney(tester);
    expect(find.text('2 of 6 lessons read'), findsOneWidget);
    expect(
      find.bySemanticsLabel(RegExp(r'^Lesson 1: .*, done$')),
      findsOneWidget,
    );
    await tapAndSettle(tester, find.text('Continue'));
    expect(find.text('Quiz 1 is on its way'), findsOneWidget);
  });

  testWidgets('last lesson: finish shows Take the final test and the map', (
    tester,
  ) async {
    usePixel8(tester);
    final h = await pumpV2(tester);
    for (var i = 1; i <= 5; i++) {
      await AppHarness.run(
        tester,
        () => h.db.userStateDao.completeLesson(
          titleId: 'roman-history',
          lessonId: 'roman-history.l0$i',
          lessonIndex: i,
        ),
      );
    }
    await openJourney(tester);
    await tester.scrollUntilVisible(
      find.text('Lesson 6'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tapAndSettle(tester, find.text('Lesson 6'));
    expect(find.text('Lesson 6 of 6'), findsOneWidget);

    // The arrow turns to page 2 first; there it finishes.
    await tapAndSettle(tester, find.bySemanticsLabel('Next page'));
    expect(find.bySemanticsLabel('Page 2 of 2'), findsOneWidget);
    expect(find.text('Topic finished'), findsNothing);
    await tapAndSettle(tester, find.bySemanticsLabel('Finish lesson'));
    // The idea card first; the last lesson skips "Well done".
    await tapAndSettle(tester, find.text('Turn it over'));
    expect(find.text('Topic finished'), findsNothing);
    await tapAndSettle(tester, find.text('Continue'));
    expect(find.text('Topic finished'), findsOneWidget);
    expect(find.text('Take the final test'), findsOneWidget);
    expect(find.textContaining('quick quiz'), findsNothing);
    expect(await completed(tester, h), hasLength(6));

    // The journey map sits under Read again.
    final readAgain = tester.getTopLeft(find.text('Read again'));
    final journey = tester.getTopLeft(find.text('Your journey'));
    expect(journey.dy, greaterThan(readAgain.dy));

    await tapAndSettle(tester, find.text('Take the final test'));
    expect(find.text('Final test is on its way'), findsOneWidget);
  });

  testWidgets('title sheet: finished shows Read again, the map under it', (
    tester,
  ) async {
    usePixel8(tester);
    final h = await pumpV2(tester);
    for (var i = 1; i <= 6; i++) {
      await AppHarness.run(
        tester,
        () => h.db.userStateDao.completeLesson(
          titleId: 'roman-history',
          lessonId: 'roman-history.l0$i',
          lessonIndex: i,
        ),
      );
    }
    await tapAndSettle(tester, find.text('Explore'));
    await tapAndSettle(
      tester,
      find.bySemanticsLabel(RegExp('^ROMAN HISTORY')).first,
    );
    expect(find.text('Read again'), findsOneWidget);
    await tapAndSettle(tester, find.text('Your journey'));
    expect(find.text('6 of 6 lessons read'), findsOneWidget);
  });

  testWidgets('200 percent text: journey and both pages lay out', (
    tester,
  ) async {
    usePixel8(tester);
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final semantics = tester.ensureSemantics();
    await pumpV2(tester);
    await openJourney(tester);
    expect(tester.takeException(), isNull);
    await tapAndSettle(tester, find.text('Continue'));
    expect(tester.takeException(), isNull);
    // TalkBack reads each card as one node with its label.
    expect(
      find.bySemanticsLabel('Behind the story. $v2Context'),
      findsOneWidget,
    );
    await tapAndSettle(tester, find.bySemanticsLabel('Next page'));
    expect(tester.takeException(), isNull);
    expect(find.bySemanticsLabel('Key point. $v2Key'), findsOneWidget);
    expect(find.bySemanticsLabel('Page 2 of 2'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('reduced motion: the page button jumps without animating', (
    tester,
  ) async {
    usePixel8(tester);
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await pumpV2(tester);
    await openJourney(tester);
    await tapAndSettle(tester, find.text('Continue'));
    await tester.tap(find.bySemanticsLabel('Next page'));
    await tester.pump();
    expect(find.bySemanticsLabel('Page 2 of 2'), findsOneWidget);
    // Only the button's own press feedback may still run.
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.hasRunningAnimations, isFalse);
  });
}
