// The Explore and Profile tabs, the streak sheet and topic search.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show TextField;
import 'package:maximus/core/widgets/widgets.dart';
import 'package:maximus/data/db/app_database.dart';
import 'package:maximus/data/models/title.dart';
import 'package:maximus/features/home/home_screen.dart';
import 'package:maximus/features/streak/streak.dart';

import '../app_harness.dart';
import '../helpers.dart';

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.tap(f);
  await AppHarness.settle(tester);
}

Future<void> _read(WidgetTester tester, AppDatabase db, int i) async {
  await AppHarness.run(
    tester,
    () => db.userStateDao.completeLesson(
      titleId: 'roman-history',
      lessonId: 'roman-history.l0$i',
      lessonIndex: i,
    ),
  );
  await AppHarness.settle(tester);
}

void main() {
  test('the greeting uses the first name when there is one', () {
    final evening = DateTime(2026, 12, 22, 20);
    expect(greetingLine(evening, 'Gurchit Singh'), 'Good evening, Gurchit');
    expect(greetingLine(evening, null), 'Good evening');
    expect(greetingLine(evening, '  '), 'Good evening');
  });

  testWidgets('search finds a topic and opens its sheet', (tester) async {
    usePixel8(tester);
    await AppHarness.pump(tester);
    await _tap(tester, find.bySemanticsLabel('Search'));
    expect(find.text('Explore by era'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'roman');
    await AppHarness.settle(tester);
    expect(find.text('Explore by era'), findsNothing);
    await _tap(tester, find.bySemanticsLabel('Roman history, 6 lessons'));
    expect(find.text('Add to study list'), findsOneWidget);
  });

  testWidgets('pulling a topic sheet down closes it', (tester) async {
    usePixel8(tester);
    await AppHarness.pump(tester);
    await _tap(tester, find.bySemanticsLabel('Search'));
    await tester.enterText(find.byType(TextField), 'roman');
    await AppHarness.settle(tester);
    await _tap(tester, find.bySemanticsLabel('Roman history, 6 lessons'));

    // Scrolled down, a pull only scrolls back up.
    await tester.dragFrom(const Offset(200, 600), const Offset(0, -200));
    await AppHarness.settle(tester);
    await tester.dragFrom(const Offset(200, 400), const Offset(0, 150));
    await AppHarness.settle(tester);
    expect(find.text('Add to study list'), findsOneWidget);
    await tester.dragFrom(const Offset(200, 400), const Offset(0, 100));
    await AppHarness.settle(tester);
    expect(find.text('Add to study list'), findsOneWidget);

    // From the top, it takes the sheet along.
    await tester.dragFrom(const Offset(200, 400), const Offset(0, 420));
    await AppHarness.settle(tester);
    expect(find.text('Add to study list'), findsNothing);
  });

  test('the topic of the week changes on Mondays only', () {
    final titles = [
      for (final id in ['vikings', 'ashoka', 'ww2'])
        TitleSummary.fromJson(
          jsonDecode(
                File('assets/dev/catalogue.json').readAsStringSync(),
              )['titles'][0]
              as Map<String, dynamic>
            ..['id'] = id
            ..['kind'] = 'topic',
        ),
    ];
    String on(int d) => topicOfTheWeek(titles, DateTime(2026, 12, d))!.id;
    // 21 December 2026 is a Monday.
    expect({for (var d = 21; d < 28; d++) on(d)}, hasLength(1));
    expect({on(20), on(21), on(28)}, hasLength(3));
    expect(topicOfTheWeek(const [], DateTime(2026)), isNull);
  });

  testWidgets('a search with no result says so and offers topics', (
    tester,
  ) async {
    usePixel8(tester);
    await AppHarness.pump(tester);
    await _tap(tester, find.text('Explore'));
    await tester.enterText(find.byType(TextField), 'zzz');
    await AppHarness.settle(tester);
    expect(find.text('Nothing on “zzz” yet'), findsOneWidget);
    expect(find.text('Topics for you'), findsOneWidget);
    await _tap(tester, find.bySemanticsLabel('Clear search'));
    expect(find.text('Explore by era'), findsOneWidget);
  });

  testWidgets('an era opens as a page and Back returns', (tester) async {
    usePixel8(tester);
    await AppHarness.pump(tester);
    await _tap(tester, find.text('Explore'));
    await _tap(tester, find.bySemanticsLabel('Ancient and medieval').first);
    expect(find.text('1 topic'), findsOneWidget);
    await _tap(tester, find.bySemanticsLabel('Back'));
    expect(find.text('1 topic'), findsNothing);
    expect(find.byType(TextField), findsOneWidget);
  });

  testWidgets('reading a lesson lights the streak', (tester) async {
    usePixel8(tester);
    final h = await AppHarness.pump(tester);
    expect(
      find.bySemanticsLabel('Streak, 0 days in a row'),
      findsOneWidget,
    );
    await _read(tester, h.db, 1);
    await _tap(tester, find.bySemanticsLabel('Streak, 1 day in a row'));
    expect(find.byType(StreakSheet), findsOneWidget);
    expect(find.text('1 of 1 lesson'), findsOneWidget);
    await _tap(tester, find.text('Done for today'));
    expect(find.byType(StreakSheet), findsNothing);
  });

  testWidgets('Profile counts ideas and badges', (tester) async {
    usePixel8(tester);
    final h = await AppHarness.pump(tester);
    await _read(tester, h.db, 1);
    await _read(tester, h.db, 2);
    await _tap(tester, find.text('Profile'));
    expect(find.text('Ada'), findsOneWidget);
    expect(find.text('ideas collected'), findsOneWidget);
    expect(find.text('1 of 10'), findsOneWidget);
    await _tap(tester, find.bySemanticsLabel('First page, earned'));
    expect(find.text('Read your first lesson'), findsOneWidget);
    await _tap(tester, find.text('Got it'));
    expect(find.byType(Max), findsWidgets);
  });
}
