// The weekly test through the whole app (docs/LEADERS_CONTRACT.md 5).
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:maximus/app/router.dart';
import 'package:maximus/data/records/record_store.dart';
import 'package:maximus/features/reader/reader_screen.dart';
import 'package:maximus/features/weekly/slim_row.dart';
import 'package:maximus/features/weekly/today_section.dart';
import 'package:material_ui/material_ui.dart';

import '../../app_harness.dart';
import 'week_world.dart';

void main() {
  testWidgets('from Home to the result, stored under its Monday', (
    tester,
  ) async {
    final w = await pumpWeek(tester, now: sunday, before: goodWeek);
    await tester.scrollUntilVisible(
      find.text('Weekly test'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('15 questions on what you read'), findsOneWidget);
    expect(find.text('One idea is back'), findsNothing);
    await tapOn(tester, find.text('Weekly test'));

    expect(find.text('Your week in 15 questions'), findsOneWidget);
    expect(find.text('2 lessons'), findsOneWidget);
    expect(find.text('2 chapters'), findsOneWidget);
    await tapOn(tester, find.text('Start the test'));

    // Wrong: why, and the way back to the lesson. No going on before that.
    expect(find.text('1 of 15'), findsOneWidget);
    expect(find.text('Continue'), findsNothing);
    await answer(tester, right: false);
    expect(find.text('Not quite'), findsOneWidget);
    expect(find.textContaining('Explanation'), findsOneWidget);
    expect(find.textContaining('Read it again in lesson'), findsOneWidget);

    // Half finished: it goes on where it stopped.
    await tapOn(tester, find.text('Continue'));
    await tapOn(tester, find.bySemanticsLabel('Back'));
    expect(find.text('Go on from question 2'), findsOneWidget);
    await tapOn(tester, find.text('Weekly test'));
    for (var i = 2; i <= 15; i++) {
      expect(find.text('$i of 15'), findsOneWidget);
      await answer(tester, right: i > 3);
      await tapOn(tester, find.text(i == 15 ? 'See result' : 'Continue'));
    }

    expect(find.text('12 of 15'), findsOneWidget);
    expect(find.text('A strong week.'), findsOneWidget);
    expect(find.text('Read these again'), findsOneWidget);
    final stored = await records(tester, w.db, RecordKind.weeklyTest);
    expect(stored.single.key, '2026-12-21');
    final data = stored.single.data;
    expect((data['score'], data['total']), (12, 15));
    expect(data['wrong_ids'], hasLength(3));
    final parts = (data['parts'] as List).cast<Map<String, dynamic>>();
    expect({for (final p in parts) p['id']}, {roman, 'napoleon'});
    for (final p in parts) {
      final bar = find.bySemanticsLabel(
        RegExp('^[^,]+, ${p['right']} of ${p['total']}\$'),
      );
      expect(bar, findsWidgets);
    }

    await tapOn(tester, find.byType(SlimRow).first);
    expect(find.byType(ReaderScreen), findsOneWidget);
    GoRouter.of(tester.element(find.byType(ReaderScreen))).pop();
    await AppHarness.settle(tester);
    await tapOn(tester, find.text('Done'));
    expect(
      find.descendant(
        of: find.byType(TodaySection),
        matching: find.byType(SlimRow),
      ),
      findsNothing,
    );
    // Opened again, it is the result, not a second go.
    await openPage(tester, AppRoute.weeklyTest);
    expect(find.text('12 of 15'), findsOneWidget);
    await w.h.dispose(tester);
  });

  testWidgets('on Saturday there is no test yet', (tester) async {
    final w = await pumpWeek(
      tester,
      now: DateTime(2026, 12, 26, 10),
      before: goodWeek,
    );
    expect(find.text('Weekly test'), findsNothing);
    await openPage(tester, AppRoute.weeklyTest);
    expect(find.text('No test yet'), findsOneWidget);
    await tapOn(tester, find.text('Go back'));
    expect(find.byType(TodaySection), findsOneWidget);
    await w.h.dispose(tester);
  });

  testWidgets('a topic and its leader of the same name are one line', (
    tester,
  ) async {
    final w = await pumpWeek(
      tester,
      now: sunday,
      before: (db, at) async {
        at(dec(22));
        await readLessons(db, 'napoleon', [3]);
        await SettingsRecordStore(db).put(RecordKind.chapter, 'napoleon.who');
        // Last week's reading is not in it.
        at(dec(20));
        await readLessons(db, roman, [1, 2]);
      },
    );
    await openPage(tester, AppRoute.weeklyTest);
    expect(find.text('1 lesson, 1 chapter'), findsOneWidget);
    expect(find.text('Roman history'), findsNothing);
    await w.h.dispose(tester);
  });

  testWidgets('no connection: error, then Try again', (tester) async {
    final w = await pumpWeek(
      tester,
      now: sunday,
      before: goodWeek,
      offline: true,
    );
    expect(find.text('Weekly test'), findsNothing);
    await openPage(tester, AppRoute.weeklyTest);
    expect(find.text('Try again'), findsOneWidget);
    w.source.offline = false;
    await tapOn(tester, find.text('Try again'));
    expect(find.text('Your week in 15 questions'), findsOneWidget);
    await w.h.dispose(tester);
  });

  testWidgets('large text fits on every page', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final w = await pumpWeek(tester, now: sunday, before: goodWeek);
    await openPage(tester, AppRoute.weeklyTest);
    await tapOn(tester, find.text('Start the test'));
    for (var i = 1; i <= 15; i++) {
      await answer(tester, right: i.isEven);
      await tapOn(tester, find.text(i == 15 ? 'See result' : 'Continue'));
    }
    expect(find.text('7 of 15'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await w.h.dispose(tester);
  });
}
