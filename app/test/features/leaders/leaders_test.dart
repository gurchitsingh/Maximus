// Home row, hub, one leader and the chapter cards, on a short Napoleon that does not change.
import 'package:drift/drift.dart' show BooleanExpressionOperators;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:maximus/app/router.dart';
import 'package:maximus/core/widgets/widgets.dart';
import 'package:maximus/data/records/record_store.dart';
import 'package:maximus/data/repositories/story_repository.dart';
import 'package:maximus/features/leaders/chapter_screen.dart';
import 'package:maximus/features/leaders/leader_screen.dart';
import 'package:maximus/features/leaders/leaders_row.dart';
import 'package:maximus/features/leaders/leaders_screen.dart';
import 'package:maximus/features/shared/picked_leaders.dart';

import '../../app_harness.dart';
import '../../fakes/fake_story_source.dart';
import '../../helpers.dart';

Future<AppHarness> _pump(
  WidgetTester tester, {
  List<String> picked = const ['napoleon', 'ashoka'],
  StorySource? source,
}) {
  usePixel8(tester);
  return AppHarness.pump(
    tester,
    overrides: [
      storySourceProvider.overrideWithValue(
        source ?? FakeStorySource(shortNapoleon: true),
      ),
      pickedLeaderIdsProvider.overrideWithValue(picked),
    ],
  );
}

Future<void> _open(WidgetTester tester, String location) async {
  tester.element(find.byType(Scaffold).first).push(location);
  await AppHarness.settle(tester);
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await AppHarness.settle(tester);
}

Future<List<String>> _keys(
  WidgetTester tester,
  AppHarness h,
  RecordKind kind,
) async {
  final rows = await AppHarness.run(
    tester,
    () => (h.db.select(
      h.db.records,
    )..where((t) => t.kind.equals(kind.value) & t.deleted.not())).get(),
  );
  return [for (final r in rows) r.key]..sort();
}

Future<void> _finish(
  WidgetTester tester,
  AppHarness h,
  List<String> chapters,
) async {
  for (final ch in chapters) {
    await AppHarness.run(
      tester,
      () => SettingsRecordStore(h.db).put(RecordKind.chapter, 'napoleon.$ch'),
    );
  }
  await AppHarness.settle(tester);
}

class _Failing implements StorySource {
  @override
  Future<String> storyJson(String path) => Future.error(StateError('down'));
}

void main() {
  testWidgets('Home shows the picked leaders, their progress and See all', (
    tester,
  ) async {
    final h = await _pump(tester);
    await _finish(tester, h, ['who', 'rise']);
    await tester.scrollUntilVisible(
      find.text('Learn from a leader'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await AppHarness.settle(tester);
    final row = find.byType(LeadersRow);
    Finder inRow(String t) => find.descendant(of: row, matching: find.text(t));
    expect(inRow('2 of 5'), findsOneWidget);
    expect(inRow('Coming soon'), findsOneWidget);

    await _tap(tester, inRow('See all'));
    expect(find.byType(LeadersScreen), findsOneWidget);
  });

  testWidgets('Home hides the section when the leaders do not load', (
    tester,
  ) async {
    await _pump(tester, source: _Failing());
    expect(find.text('Learn from a leader'), findsNothing);
  });

  testWidgets('The hub dims the leaders who are not ready', (tester) async {
    await _pump(tester, picked: const ['napoleon']);
    await _open(tester, AppRoute.leaders.path);
    expect(find.text('Your leaders'), findsOneWidget);
    expect(find.text('Start from my problem'), findsOneWidget);
    expect(find.text('Two leaders, one problem'), findsOneWidget);
    expect(find.bySemanticsLabel('My playbook'), findsOneWidget);

    final soon = find.bySemanticsLabel('Ashoka, Coming soon');
    await tester.scrollUntilVisible(
      soon,
      200,
      scrollable: find
          .descendant(
            of: find.byType(LeadersScreen),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.tap(soon, warnIfMissed: false);
    await AppHarness.settle(tester);
    expect(find.byType(LeaderScreen), findsNothing);
  });

  testWidgets('The hub offers to try again when it cannot load', (
    tester,
  ) async {
    await _pump(tester, source: _Failing());
    await _open(tester, AppRoute.leaders.path);
    expect(find.text('Try again'), findsOneWidget);
  });

  testWidgets('A later chapter and the chat stay locked', (tester) async {
    await _pump(tester);
    await _open(tester, '/leaders/napoleon');
    expect(find.text('Continue chapter 1'), findsOneWidget);
    expect(find.text('Opens after chapter 5'), findsOneWidget);
    await _tap(tester, find.text('How he won power'));
    expect(find.byType(ChapterScreen), findsNothing);
    expect(find.bySemanticsLabel('Sources'), findsOneWidget);
  });

  testWidgets('All chapters done opens the chat', (tester) async {
    final h = await _pump(tester);
    await _finish(tester, h, ['who', 'rise', 'keep', 'overcome', 'yours']);
    await _open(tester, '/leaders/napoleon');
    expect(find.widgetWithText(PrimaryButton, 'Ask Napoleon'), findsOneWidget);
    expect(find.text('Tell him what is bothering you'), findsOneWidget);
    expect(find.textContaining('Continue chapter'), findsNothing);
  });

  testWidgets('Cards: arrows, tap, swipe, choice, try and records', (
    tester,
  ) async {
    final h = await _pump(tester);
    await _open(tester, '/leaders/napoleon');
    await _tap(tester, find.text('Continue chapter 1'));

    expect(find.bySemanticsLabel('Card 1 of 7'), findsOneWidget);
    expect(find.text('From lesson 1'), findsOneWidget);
    // Its only card is its last.
    expect(await _keys(tester, h, RecordKind.chapter), ['napoleon.who']);

    await _tap(tester, find.bySemanticsLabel('Next'));
    expect(find.text('At first, nobody listened'), findsOneWidget);
    await tester.fling(
      find.text('At first, nobody listened'),
      const Offset(-300, 0),
      1000,
    );
    await AppHarness.settle(tester);
    expect(find.text('Keep the high ground'), findsOneWidget);
    expect(find.bySemanticsLabel('Next'), findsNothing);

    await _tap(tester, find.text('Keep the high ground'));
    expect(
      find.textContaining('You said: keep the high ground. He pretended'),
      findsOneWidget,
    );
    expect(find.text('Our take'), findsOneWidget);
    // The chapter is not done until its last card.
    expect(await _keys(tester, h, RecordKind.chapter), [
      'napoleon.rise',
      'napoleon.who',
    ]);

    // A tap on the words turns the card.
    await _tap(tester, find.text('He gave it up on purpose'));
    await _tap(tester, find.bySemanticsLabel('Next'));
    await _tap(tester, find.bySemanticsLabel('Next'));
    expect(find.text('Try today'), findsOneWidget);
    expect(await _keys(tester, h, RecordKind.chapter), [
      'napoleon.keep',
      'napoleon.overcome',
      'napoleon.rise',
      'napoleon.who',
      'napoleon.yours',
    ]);

    await _tap(tester, find.text("I'll try it today"));
    expect(find.text('Saved to your playbook'), findsOneWidget);
    expect(await _keys(tester, h, RecordKind.habit), ['napoleon.yours-1']);

    await _tap(tester, find.text('Saved to your playbook'));
    expect(find.byType(ChapterScreen), findsNothing);
    expect(find.widgetWithText(PrimaryButton, 'Ask Napoleon'), findsOneWidget);
  });

  testWidgets('Finishing a chapter again keeps its first record', (
    tester,
  ) async {
    final h = await _pump(tester);
    await _finish(tester, h, ['who']);
    Future<DateTime> savedAt() async => (await AppHarness.run(
      tester,
      () => h.db.select(h.db.records).getSingle(),
    )).updatedAt;
    final first = await savedAt();
    await _open(tester, '/leaders/napoleon/chapter/who');
    expect(await savedAt(), first);
  });

  testWidgets('A card from two lessons names both', (tester) async {
    await _pump(tester, source: FakeStorySource());
    await _open(tester, '/leaders/napoleon/chapter/overcome');
    expect(find.text('From lessons 4 and 5'), findsOneWidget);
  });

  testWidgets('Reduce motion shows each card at once', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await _pump(tester);
    await _open(tester, '/leaders/napoleon/chapter/who');
    await tester.tap(find.bySemanticsLabel('Next'));
    await tester.pump();
    expect(tester.hasRunningAnimations, isFalse);
    expect(find.text('At first, nobody listened'), findsOneWidget);
  });

  testWidgets('Large text does not overflow', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await _pump(tester);
    for (final location in [
      AppRoute.leaders.path,
      '/leaders/napoleon',
      '/leaders/napoleon/chapter/keep',
    ]) {
      await _open(tester, location);
      expect(tester.takeException(), isNull, reason: location);
    }
  });
}
