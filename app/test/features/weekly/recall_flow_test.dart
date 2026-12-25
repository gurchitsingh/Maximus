// An idea comes back, through the whole app (docs/LEADERS_CONTRACT.md 5).
import 'package:flutter_test/flutter_test.dart';
import 'package:maximus/app/router.dart';
import 'package:maximus/data/db/app_database.dart';
import 'package:maximus/data/records/record_store.dart';
import 'package:maximus/features/weekly/question_page.dart';
import 'package:material_ui/material_ui.dart';

import 'week_world.dart';

void main() {
  /// Lesson 1 finished on the 20th, its question missed on the 21st, two
  /// more missed on the 22nd.
  Future<void> missed(AppDatabase db, void Function(DateTime) at) async {
    at(dec(20));
    await readLessons(db, roman, [1]);
    at(dec(21));
    await missQuestion(db, '$roman.m11');
    at(dec(22));
    await missQuestion(db, '$roman.m13');
  }

  testWidgets('not before three days', (tester) async {
    final w = await pumpWeek(tester, now: dec(23), before: missed);
    expect(find.text('One idea is back'), findsNothing);
    await openPage(tester, AppRoute.recall);
    expect(find.text('Nothing to remember today'), findsOneWidget);
    await w.h.dispose(tester);
  });

  testWidgets('right moves it on, and that is all for today', (
    tester,
  ) async {
    final w = await pumpWeek(tester, now: dec(25), before: missed);
    await tester.scrollUntilVisible(
      find.text('One idea is back'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tapOn(tester, find.text('One idea is back'));
    expect(find.text('Do you remember?'), findsOneWidget);
    // The lesson was finished five days ago, not when it was missed.
    expect(find.text('You read this 5 days ago'), findsOneWidget);
    expect(find.text('1 of 1'), findsOneWidget);
    expect(find.text('Prompt $roman.m11?'), findsOneWidget);
    await answer(tester, right: true);
    expect(find.text('Correct'), findsOneWidget);
    final stored = await records(tester, w.db, RecordKind.recall);
    expect(stored.single.key, '$roman.m11');
    expect(stored.single.data, {'box': 2, 'due': '2027-01-01'});
    await tapOn(tester, find.text('Continue'));
    expect(find.byType(QuestionPage), findsNothing);
    expect(find.text('One idea is back'), findsNothing);
    await w.h.dispose(tester);
  });

  testWidgets('wrong starts it again', (tester) async {
    final w = await pumpWeek(tester, now: dec(25), before: missed);
    await openPage(tester, AppRoute.recall);
    await answer(tester, right: false);
    final stored = await records(tester, w.db, RecordKind.recall);
    expect(stored.single.data, {'box': 1, 'due': '2026-12-28'});
    await w.h.dispose(tester);
  });

  testWidgets('a question missed in the weekly test comes back too', (
    tester,
  ) async {
    final w = await pumpWeek(
      tester,
      now: dec(30),
      before: (db, at) async {
        at(dec(27));
        await SettingsRecordStore(db).put(
          RecordKind.weeklyTest,
          '2026-12-21',
          {
            'score': 4,
            'total': 5,
            'parts': [
              {'id': roman, 'right': 4, 'total': 5},
            ],
            'wrong_ids': ['$roman.f21'],
          },
        );
      },
    );
    await openPage(tester, AppRoute.recall);
    expect(find.text('Prompt $roman.f21?'), findsOneWidget);
    // Its lesson was never finished: no day is claimed.
    expect(find.textContaining('You read this'), findsNothing);
    await w.h.dispose(tester);
  });
}
