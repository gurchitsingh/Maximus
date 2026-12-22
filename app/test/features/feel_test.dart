// Haptics at the four moments (quiz answer, onboarding pick, study list,
// lesson finish), dimmed quiz options, and every main screen at 200% text on
// a small phone (APP_AUDIT A1 to A3, A5).
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:maximus/app/router.dart';
import 'package:maximus/core/theme/tokens.dart';
import 'package:maximus/core/widgets/widgets.dart';
import 'package:maximus/data/models/title.dart';
import 'package:maximus/data/providers.dart';
import 'package:maximus/features/onboarding/onboarding_data.dart';
import 'package:maximus/features/quiz/quiz_widgets.dart';

import '../app_harness.dart';
import '../fakes/topics_source.dart';
import '../fakes/v2_content.dart';
import '../helpers.dart';

const _roman = 'roman-history';
const _light = 'HapticFeedbackType.lightImpact';
const _medium = 'HapticFeedbackType.mediumImpact';
const _heavy = 'HapticFeedbackType.heavyImpact';
const _click = 'HapticFeedbackType.selectionClick';

List<Object?> _recordHaptics(WidgetTester tester) {
  final calls = <Object?>[];
  final m = tester.binding.defaultBinaryMessenger;
  m.setMockMethodCallHandler(SystemChannels.platform, (call) async {
    if (call.method == 'HapticFeedback.vibrate') calls.add(call.arguments);
    return null;
  });
  addTearDown(() => m.setMockMethodCallHandler(SystemChannels.platform, null));
  return calls;
}

GoRouter _router(WidgetTester tester) =>
    GoRouter.of(tester.element(find.byType(Scaffold).first));

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.tap(f);
  await AppHarness.settle(tester);
}

Future<void> _openLesson(WidgetTester tester, String id, {int? page}) async {
  final path = AppRoute.reader.location({'titleId': _roman, 'lessonId': id});
  _router(tester).push(page == null ? path : '$path?page=$page');
  await AppHarness.settle(tester);
}

/// The dim opacity of each option on screen, in order.
List<double> _optionOpacities(WidgetTester tester) => [
  for (final e in find.byType(AnswerMotion).evaluate())
    tester
        .widget<AnimatedOpacity>(
          find.descendant(
            of: find.byWidget(e.widget),
            matching: find.byType(AnimatedOpacity),
          ),
        )
        .opacity,
];

void main() {
  group('haptics', () {
    testWidgets('quiz: light when right, medium when wrong; others dim', (
      tester,
    ) async {
      usePixel8(tester);
      final calls = _recordHaptics(tester);
      await AppHarness.pump(tester);
      _router(tester).push(AppRoute.quiz.location({'titleId': _roman}));
      await AppHarness.settle(tester);
      final d = await AppHarness.run<TitleDetail>(
        tester,
        () => ProviderScope.containerOf(
          tester.element(find.byType(Scaffold).first),
        ).read(titleDetailProvider(_roman).future),
      );

      for (final right in [true, false]) {
        calls.clear();
        final q = d.quiz.firstWhere(
          (q) => find.text(q.prompt).evaluate().isNotEmpty,
        );
        expect(_optionOpacities(tester), everyElement(1.0));
        final pick = right ? q.correctIndex : (q.correctIndex + 1) % 4;
        await _tap(tester, find.widgetWithText(AnswerOption, q.options[pick]));
        expect(calls, [right ? _light : _medium]);
        expect(_optionOpacities(tester), [
          for (var i = 0; i < 4; i++)
            i == pick || i == q.correctIndex ? 1.0 : MxMotion.dimmed,
        ]);
        await _tap(tester, find.text('Next'));
      }
    });

    testWidgets('onboarding tiles click; a refused sixth pick does not', (
      tester,
    ) async {
      usePixel8(tester);
      final calls = _recordHaptics(tester);
      await AppHarness.pump(
        tester,
        contentSource: TopicsSource(),
        onboarded: false,
      );
      _router(tester).go(OnboardingStep.leaders.path);
      await AppHarness.settle(tester);
      calls.clear();
      final names = [for (final l in OnboardingLeaders.all) l.name];
      for (final n in names.take(OnboardingLeaders.max)) {
        await _tap(tester, find.text(n));
      }
      expect(calls, List.filled(OnboardingLeaders.max, _click));
      await _tap(tester, find.text(names[OnboardingLeaders.max]));
      expect(calls, hasLength(OnboardingLeaders.max));
    });

    testWidgets('one-page lesson: finishing it is a heavy tap', (tester) async {
      usePixel8(tester);
      final calls = _recordHaptics(tester);
      await AppHarness.pump(tester);
      await _openLesson(tester, '$_roman.l01');
      expect(calls, isEmpty);
      await tester.tap(find.bySemanticsLabel('Next lesson'));
      await AppHarness.settle(tester);
      expect(calls, [_heavy]);
    });

    testWidgets('two-page lesson: once, on reaching the last page', (
      tester,
    ) async {
      usePixel8(tester);
      final calls = _recordHaptics(tester);
      await AppHarness.pump(tester, contentSource: V2DevSource());
      await _openLesson(tester, '$_roman.l01');
      await tester.tap(find.bySemanticsLabel('Next page'));
      await AppHarness.settle(tester);
      expect(calls, [_heavy]);
      await tester.tap(find.bySemanticsLabel('Previous page'));
      await AppHarness.settle(tester);
      await tester.tap(find.bySemanticsLabel('Next page'));
      await AppHarness.settle(tester);
      expect(calls, [_heavy]);
    });

    testWidgets('opening a lesson on its last page is not a finish', (
      tester,
    ) async {
      usePixel8(tester);
      final calls = _recordHaptics(tester);
      await AppHarness.pump(tester, contentSource: V2DevSource());
      await _openLesson(tester, '$_roman.l01', page: 2);
      expect(find.text('Page 2 of 2'), findsOneWidget);
      expect(calls, isEmpty);
    });
  });

  group('200% text on a 360 x 640 phone', () {
    void small(WidgetTester tester) {
      tester.view.devicePixelRatio = 2;
      tester.view.physicalSize = const Size(720, 1280);
      tester.platformDispatcher.textScaleFactorTestValue = 2.0;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    }

    final screens = {
      'home': AppRoute.home.path,
      'explore': AppRoute.explore.path,
      'era': AppRoute.era.location({'group': 'ancient-medieval'}),
      'library': AppRoute.library.path,
      'profile': AppRoute.profile.path,
      'feed': AppRoute.feed.path,
      'settings': AppRoute.settings.path,
      'title sheet': '/sheet/$_roman',
      'journey': AppRoute.journey.location({'titleId': _roman}),
      'reader': AppRoute.reader.location({
        'titleId': _roman,
        'lessonId': '$_roman.l01',
      }),
      'quiz': AppRoute.quiz.location({'titleId': _roman}),
      'chat': '/title/$_roman/chat',
    };
    for (final MapEntry(:key, :value) in screens.entries) {
      testWidgets('$key lays out', (tester) async {
        small(tester);
        await AppHarness.pump(tester);
        _router(tester).go(value);
        await AppHarness.settle(tester);
        expect(tester.takeException(), isNull);
        // Down the page too: lists build their rows as they scroll in.
        for (var i = 0; i < 6; i++) {
          await tester.dragFrom(const Offset(180, 400), const Offset(0, -350));
          await tester.pump(const Duration(milliseconds: 300));
          expect(tester.takeException(), isNull, reason: 'scroll $i');
        }
        await AppHarness.settle(tester);
      });
    }

    for (final step in OnboardingStep.values) {
      testWidgets('onboarding ${step.name} lays out', (tester) async {
        small(tester);
        await AppHarness.pump(
          tester,
          contentSource: TopicsSource(),
          onboarded: false,
        );
        _router(tester).go(step.path);
        await AppHarness.settle(tester);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('signed out: welcome, sign in and sign up lay out', (
      tester,
    ) async {
      small(tester);
      await AppHarness.pump(tester, signedIn: false, onboarded: false);
      expect(tester.takeException(), isNull);
      for (final r in ['/sign-in', '/sign-up']) {
        _router(tester).go(r);
        await AppHarness.settle(tester);
        expect(tester.takeException(), isNull, reason: r);
      }
    });

    testWidgets('Browse topics still scrolls to the topics', (tester) async {
      small(tester);
      await AppHarness.pump(tester);
      _router(tester).go(AppRoute.library.path);
      await AppHarness.settle(tester);
      await _tap(tester, find.text('Browse topics'));
      expect(find.text('Topics for you').hitTestable(), findsOneWidget);
    });

    testWidgets('the empty study list stays short above the posters', (
      tester,
    ) async {
      await AppHarness.pump(tester);
      _router(tester).go(AppRoute.library.path);
      await AppHarness.settle(tester);
      final top = tester.getTopLeft(find.text('Your study list')).dy;
      final hero = tester.getTopLeft(find.byType(HeroBanner)).dy;
      expect(hero - top, lessThan(200));
    });

    testWidgets('empty and error states scroll to their button', (
      tester,
    ) async {
      small(tester);
      for (final state in [
        (VoidCallback tap) => EmptyState(
          art: const ColoredBox(color: Colors.red),
          title: 'Your feed is empty right now',
          body: 'Add a topic to your study list and its facts land here.',
          actionLabel: 'Act',
          onAction: tap,
        ),
        (VoidCallback tap) => ErrorState(
          title: 'Could not load the library',
          body: 'Something went wrong on our side. ' * 5,
          onRetry: tap,
        ),
      ]) {
        var taps = 0;
        await tester.pumpWidget(themed(state(() => taps++)));
        expect(tester.takeException(), isNull);
        final button = find.byType(MxPressable);
        await tester.ensureVisible(button);
        await tester.pumpAndSettle();
        await tester.tap(button);
        await tester.pumpAndSettle();
        expect(taps, 1);
      }
    });
  });

  testWidgets('chips and compact segments are 48 dp tap targets that grow', (
    tester,
  ) async {
    Widget all() => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SourceChip(label: 'From lesson 4', onPressed: () {}),
        SuggestionChip(label: 'Who was Augustus?', onPressed: () {}),
        SegmentedChoice<int>(
          options: const [1, 2],
          value: 1,
          labelOf: (i) => 'By era $i',
          onChanged: (_) {},
          compact: true,
        ),
      ],
    );
    await tester.pumpWidget(themed(all()));
    for (final e in find.byType(MxPressable).evaluate()) {
      expect(e.size!.height, 48);
    }
    // Three segments stack at large text, so no word breaks in the middle.
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(
      themed(
        SegmentedChoice<String>(
          options: const ['Small', 'Medium', 'Large'],
          value: 'Small',
          labelOf: (s) => s,
          onChanged: (_) {},
        ),
      ),
    );
    final tops = [
      for (final s in ['Small', 'Medium', 'Large'])
        tester.getTopLeft(find.text(s)).dy,
    ];
    expect(tops.toSet(), hasLength(3));
  });

  test('no fixed-height box holds a button in lib', () {
    // SizedBox(height: 40..60) directly around a pressable clips at 200%.
    final fixed = RegExp(
      r'SizedBox\(\s*height: \d+,\s*(width: [^,]+,\s*)?'
      r'child: (MxPressable|PrimaryButton|SecondaryButton|TextField)\(',
    );
    for (final f in Directory('lib').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      expect(fixed.hasMatch(f.readAsStringSync()), isFalse, reason: f.path);
    }
  });
}
