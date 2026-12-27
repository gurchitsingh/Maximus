// Meanwhile in the world: the Explore tile, the years, and opening a lesson.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:maximus/core/widgets/widgets.dart';
import 'package:maximus/data/repositories/story_repository.dart';
import 'package:maximus/features/meanwhile/meanwhile_screen.dart';
import 'package:maximus/features/meanwhile/meanwhile_tile.dart';
import 'package:maximus/features/meanwhile/meanwhile_words.dart';
import 'package:maximus/features/reader/reader_screen.dart';
import 'package:maximus/features/shared/story_image.dart';

import '../../app_harness.dart';
import '../../fakes/fake_story_source.dart';
import '../../helpers.dart';

/// Two years, one of them BCE, pointing at a title the dev assets have.
class _Small implements StorySource {
  static Map<String, dynamic> _place(String place, String title) => {
    'place': place,
    'text': 'Something happens in $place.',
    'image': 'leader:napoleon',
    'lesson': {'title_id': title, 'index': 2},
  };

  @override
  Future<String> storyJson(String path) async => jsonEncode({
    'years': [
      {
        'year': -300,
        'places': [_place('Rome', 'roman-history')],
      },
      {
        'year': 1799,
        'places': [
          _place('Paris', 'roman-history'),
          _place('Lahore', 'not-there'),
        ],
      },
    ],
  });
}

/// A topic place first, then a portrait.
class _Topics implements StorySource {
  @override
  Future<String> storyJson(String path) async => jsonEncode({
    'years': [
      {
        'year': 1799,
        'places': [
          {
            ..._Small._place('Rome', 'roman-history'),
            'image': 'topic:roman-history',
          },
          _Small._place('Paris', 'roman-history'),
        ],
      },
    ],
  });
}

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.tap(f);
  await AppHarness.settle(tester);
}

Future<void> _openFromExplore(WidgetTester tester, StorySource source) async {
  usePixel8(tester);
  await AppHarness.pump(
    tester,
    overrides: [storySourceProvider.overrideWithValue(source)],
  );
  await _tap(tester, find.bySemanticsLabel('Search'));
  await _tap(tester, find.byType(MeanwhileTile));
  expect(find.byType(MeanwhileScreen), findsOneWidget);
}

void main() {
  test('years before the common era say BCE', () {
    expect(yearLabel(-300), '300 BCE');
    expect(yearLabel(1799), '1799');
  });

  testWidgets('the tile opens on 1799 with the real places', (tester) async {
    await _openFromExplore(tester, FakeStorySource());
    expect(find.text('1799'), findsOneWidget);
    expect(find.text('Napoleon takes power in a coup.'), findsOneWidget);
    expect(find.text('Lahore'), findsOneWidget);
  });

  testWidgets('a topic place is a calm card, never a picture card', (
    tester,
  ) async {
    await _openFromExplore(tester, _Topics());
    // Only the portrait place fills its card; the topic has a small cover.
    final screen = find.byType(MeanwhileScreen);
    final pictures = tester.widgetList<StoryImage>(
      find.descendant(of: screen, matching: find.byType(StoryImage)),
    );
    expect([for (final p in pictures) p.reference], ['leader:napoleon']);
    final cover = find.descendant(of: screen, matching: find.byType(TitleArt));
    expect(tester.getSize(cover), const Size(44, 66));
    expect(find.text('Read more'), findsOneWidget);
    await _tap(tester, find.text('Something happens in Rome.'));
    final reader = tester.widget<ReaderScreen>(find.byType(ReaderScreen));
    expect(reader.titleId, 'roman-history');
  });

  testWidgets('a calm card fits large text on a small phone', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await _openFromExplore(tester, _Topics());
    tester.view.physicalSize = const Size(840, 1700);
    await AppHarness.settle(tester);
    await tester.ensureVisible(find.text('Read more'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('the tile uses only portraits and scenes', (tester) async {
    usePixel8(tester);
    await AppHarness.pump(
      tester,
      overrides: [storySourceProvider.overrideWithValue(_Topics())],
    );
    await _tap(tester, find.bySemanticsLabel('Search'));
    final pictures = tester.widgetList<StoryImage>(
      find.descendant(
        of: find.byType(MeanwhileTile),
        matching: find.byType(StoryImage),
      ),
    );
    expect([for (final p in pictures) p.reference], ['leader:napoleon']);
    expect(find.text('1799, in Paris'), findsOneWidget);
  });

  testWidgets('arrows and swipe change the year', (tester) async {
    await _openFromExplore(tester, _Small());
    await _tap(tester, find.bySemanticsLabel('Earlier year'));
    expect(find.text('300 BCE'), findsOneWidget);
    expect(find.text('Rome'), findsOneWidget);
    // The first year: nothing earlier.
    await _tap(tester, find.bySemanticsLabel('Earlier year'));
    expect(find.text('300 BCE'), findsOneWidget);

    await tester.drag(find.byType(PageView), const Offset(-350, 0));
    await AppHarness.settle(tester);
    expect(find.text('1799'), findsOneWidget);
    expect(find.text('Paris'), findsOneWidget);
  });

  testWidgets('a card opens its lesson in the reader', (tester) async {
    await _openFromExplore(tester, _Small());
    await _tap(tester, find.text('Something happens in Paris.'));
    final reader = tester.widget<ReaderScreen>(find.byType(ReaderScreen));
    expect(reader.titleId, 'roman-history');
    expect(reader.lessonId, 'roman-history.l02');
  });

  testWidgets('a lesson that cannot load says so', (tester) async {
    await _openFromExplore(tester, _Small());
    await _tap(tester, find.text('Something happens in Lahore.'));
    expect(find.byType(ReaderScreen), findsNothing);
    expect(find.text('Could not open the lesson. Try again.'), findsOneWidget);
  });

  testWidgets('without the data the tile hides', (tester) async {
    usePixel8(tester);
    await AppHarness.pump(tester);
    await _tap(tester, find.bySemanticsLabel('Search'));
    expect(find.text('Explore by era'), findsOneWidget);
    expect(find.text('Meanwhile in the world'), findsNothing);
  });

  testWidgets('a failed load offers to try again', (tester) async {
    await tester.pumpWidget(themed(const MeanwhileScreen()));
    await AppHarness.settle(tester);
    expect(find.text('Try again'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await AppHarness.settle(tester);
  });
}
