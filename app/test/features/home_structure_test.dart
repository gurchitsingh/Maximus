// Home structure: Continue card on top, the section order, Library with the
// study list first, the four tabs, empty states and the Android back button.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart' show Scaffold, Size;
import 'package:maximus/core/widgets/widgets.dart';
import 'package:maximus/data/db/app_database.dart';
import 'package:maximus/data/repositories/content_source.dart';
import 'package:maximus/data/repositories/on_this_day_repository.dart';
import 'package:maximus/features/factday/fact_of_the_day.dart';
import 'package:maximus/features/home/home_screen.dart';
import 'package:maximus/features/on_this_day/on_this_day_card.dart';
import 'package:maximus/features/reader/reader_screen.dart';

import '../app_harness.dart';
import '../fakes/v2_quiz_content.dart';
import '../helpers.dart';

/// The sample On This Day, re-dated to today so the card shows.
class TodayOtd implements OnThisDaySource {
  @override
  Future<String> onThisDayJson(String mmdd) {
    final j = jsonDecode(
      File('assets/dev/on-this-day.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    return Future.value(jsonEncode(j..['date'] = mmdd));
  }
}

Future<void> tapAndSettle(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.tap(f);
  await AppHarness.settle(tester);
}

Future<void> complete(WidgetTester tester, AppDatabase db, int i) async {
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

Future<void> add(WidgetTester tester, AppDatabase db, String id) async {
  await AppHarness.run(tester, () => db.userStateDao.addToStudyList(id));
  await AppHarness.settle(tester);
}

Future<AppHarness> pump(WidgetTester tester, {ContentSource? source}) {
  usePixel8(tester);
  return AppHarness.pump(tester, contentSource: source);
}

/// Android system back. Returns false when the app would close.
Future<bool> systemBack(WidgetTester tester) async {
  final handled = await tester.binding.handlePopRoute();
  await AppHarness.settle(tester);
  return handled;
}

void main() {
  group('Continue card', () {
    testWidgets('a new user sees it, with the first node and no progress', (
      tester,
    ) async {
      final h = await pump(tester);
      await add(tester, h.db, 'roman-history');
      final card = find.byType(ResumeCard);
      expect(card, findsOneWidget);
      expect(find.text('CONTINUE · ROMAN HISTORY'), findsOneWidget);
      expect(find.text('Lesson 1: A village on seven hills'), findsOneWidget);
      expect(find.text('0 of 6 lessons read'), findsOneWidget);
      expect(
        find.descendant(of: card, matching: find.text('Continue')),
        findsOneWidget,
      );
    });

    testWidgets('it is there with an empty study list and no history', (
      tester,
    ) async {
      await pump(tester);
      expect(find.byType(ResumeCard), findsOneWidget);
    });

    testWidgets('one tap opens the next lesson', (tester) async {
      final h = await pump(tester);
      await add(tester, h.db, 'roman-history');
      await tapAndSettle(tester, find.byType(ResumeCard));
      expect(find.byType(ReaderScreen), findsOneWidget);
      expect(find.text('Lesson 1 of 6'), findsOneWidget);
    });

    testWidgets('after two lessons of a v2 title the next node is Quiz 1', (
      tester,
    ) async {
      // The bundled roman-history is v1, which has no mini quizzes.
      usePixel8(tester);
      final h = await AppHarness.pump(tester, contentSource: V2QuizDevSource());
      await complete(tester, h.db, 1);
      await complete(tester, h.db, 2);
      expect(
        find.text('Quiz 1: Quick check on lessons 1 and 2'),
        findsOneWidget,
      );
      expect(find.text('2 of 6 lessons read'), findsOneWidget);
    });

    testWidgets('a started title wins over an unstarted study title', (
      tester,
    ) async {
      final h = await pump(tester);
      await add(tester, h.db, 'chanakya');
      await complete(tester, h.db, 1);
      final w = tester.widget<ResumeCard>(find.byType(ResumeCard));
      expect(w.titleName, 'Roman history');
    });
  });

  testWidgets('Home order: Continue, study list, topics, fact, On This Day', (
    tester,
  ) async {
    usePixel8(tester);
    tester.view.physicalSize = const Size(1080, 6000);
    final h = await AppHarness.pump(
      tester,
      overrides: [
        onThisDaySourceProvider.overrideWithValue(TodayOtd()),
        factsSourceProvider.overrideWithValue(
          () async => jsonEncode({
            'version': 1,
            'facts': [
              {
                'id': 'fd001',
                'title_id': 'roman-history',
                'text': 'Only a test fact.',
              },
            ],
          }),
        ),
      ],
    );
    await add(tester, h.db, 'roman-history');
    double y(Finder f) => tester.getTopLeft(f).dy;
    final ys = [
      y(find.byType(ResumeCard)),
      y(find.text('Your study list')),
      y(find.text('Topics for you')),
      y(find.text('Only a test fact.')),
      y(find.text(onThisDayKicker(DateTime.now()))),
    ];
    expect(ys, [...ys]..sort());
  });

  testWidgets('Home has no quiz scores section until there is a score', (
    tester,
  ) async {
    await pump(tester);
    expect(find.text('Your quiz scores'), findsNothing);
  });

  group('Library', () {
    testWidgets('the study list is above the featured title', (tester) async {
      final h = await pump(tester);
      await add(tester, h.db, 'roman-history');
      await tapAndSettle(tester, find.text('Library'));
      expect(
        tester.getTopLeft(find.text('Your study list')).dy,
        lessThan(tester.getTopLeft(find.byType(HeroBanner)).dy),
      );
    });

    testWidgets('one primary action: Continue with a study list', (
      tester,
    ) async {
      final h = await pump(tester);
      await add(tester, h.db, 'roman-history');
      await tapAndSettle(tester, find.text('Library'));
      expect(find.byType(PrimaryButton), findsOneWidget);
      expect(find.widgetWithText(PrimaryButton, 'Continue'), findsOneWidget);
      expect(find.byType(PillCta), findsNothing);
      await tapAndSettle(tester, find.text('Continue'));
      expect(find.text('Lesson 1 of 6'), findsOneWidget);
    });

    testWidgets('one primary action: Browse topics with an empty list', (
      tester,
    ) async {
      await pump(tester);
      await tapAndSettle(tester, find.text('Library'));
      expect(find.text('Your study list is empty'), findsOneWidget);
      expect(find.byType(PrimaryButton), findsOneWidget);
      expect(find.widgetWithText(PrimaryButton, 'Browse topics'), findsOne);
      expect(find.byType(PillCta), findsNothing);
    });
  });

  group('tabs', () {
    testWidgets('four tabs, same labels and icons on every tab', (
      tester,
    ) async {
      await pump(tester);
      for (final label in ['Library', 'Feed', 'Settings', 'Home']) {
        await tester.tap(find.bySemanticsLabel(label).last);
        await AppHarness.settle(tester);
        final bar = tester.widget<MxNavBar>(find.byType(MxNavBar));
        expect(
          [for (final i in bar.items) (i.label, i.icon)],
          [
            ('Home', MxIcons.home),
            ('Library', MxIcons.library),
            ('Feed', MxIcons.feed),
            ('Settings', MxIcons.settings),
          ],
        );
        expect(bar.items[bar.currentIndex].label, label);
      }
    });
  });

  group('Android back', () {
    final exits = <String>[];

    setUp(() {
      exits.clear();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
            if (call.method == 'SystemNavigator.pop') exits.add(call.method);
            return null;
          });
    });
    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null);
    });

    for (final tab in ['Library', 'Feed', 'Settings']) {
      testWidgets('from $tab goes to Home', (tester) async {
        await pump(tester);
        await tester.tap(find.bySemanticsLabel(tab).last);
        await AppHarness.settle(tester);
        expect(await systemBack(tester), isTrue);
        expect(find.byType(HomeScreen), findsOneWidget);
        expect(exits, isEmpty);
      });
    }

    testWidgets('from Home leaves the app', (tester) async {
      await pump(tester);
      expect(await systemBack(tester), isFalse);
    });

    testWidgets('from a lesson opened by Continue returns to Home', (
      tester,
    ) async {
      final h = await pump(tester);
      await add(tester, h.db, 'roman-history');
      await tapAndSettle(tester, find.byType(ResumeCard));
      expect(await systemBack(tester), isTrue);
      expect(find.byType(ReaderScreen), findsNothing);
      expect(find.byType(HomeScreen), findsOneWidget);
    });

    testWidgets('from a title sheet closes the sheet only', (tester) async {
      await pump(tester);
      await tapAndSettle(tester, find.text('Library'));
      await tapAndSettle(tester, find.byType(HeroBanner));
      expect(find.text('Add to study list'), findsOneWidget);
      expect(await systemBack(tester), isTrue);
      expect(find.text('Add to study list'), findsNothing);
      expect(find.byType(HeroBanner), findsOneWidget);
    });

    testWidgets('onboarding step 2 goes to step 1', (tester) async {
      usePixel8(tester);
      await AppHarness.pump(tester, onboarded: false);
      await tapAndSettle(tester, find.text('Continue'));
      expect(find.text('Step 2 of 5'), findsOneWidget);
      expect(await systemBack(tester), isTrue);
      expect(find.text('Step 1 of 5'), findsOneWidget);
    });

    testWidgets('Create account goes back to Sign in', (tester) async {
      usePixel8(tester);
      await AppHarness.pump(tester, signedIn: false, onboarded: false);
      final router = GoRouter.of(tester.element(find.byType(Scaffold).first));
      router.go('/sign-up');
      await AppHarness.settle(tester);
      expect(await systemBack(tester), isTrue);
      expect(router.state.uri.path, '/sign-in');
      expect(exits, isEmpty);
    });

    testWidgets('onboarding step 1 leaves the app when signed in', (
      tester,
    ) async {
      usePixel8(tester);
      await AppHarness.pump(tester, onboarded: false);
      expect(find.text('Step 1 of 5'), findsOneWidget);
      expect(await systemBack(tester), isFalse);
    });
  });

  testWidgets('onboarding ends on Home with Continue visible', (tester) async {
    usePixel8(tester);
    await AppHarness.pump(tester, onboarded: false);
    for (var i = 1; i <= 3; i++) {
      await tapAndSettle(tester, find.text('Skip'));
    }
    await tapAndSettle(tester, find.text('Continue'));
    await tapAndSettle(tester, find.text('Skip'));
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.byType(ResumeCard), findsOneWidget);
  });
}
