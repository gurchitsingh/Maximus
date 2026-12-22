// Micro-interactions: press-down, selection hop, plus-to-tick, underline
// draw and the quiz option hop and dim. Each has a reduce motion check.
import 'package:flutter/gestures.dart' show kPressTimeout;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:maximus/core/theme/tokens.dart';
import 'package:maximus/core/widgets/widgets.dart';
import 'package:maximus/features/quiz/quiz_widgets.dart';

import '../../helpers.dart';

double _pressScale(WidgetTester tester) => tester
    .widget<ScaleTransition>(
      find.descendant(
        of: find.byType(PressDown),
        matching: find.byType(ScaleTransition),
      ),
    )
    .scale
    .value;

double _drawn(WidgetTester tester) => tester
    .widgetList<CustomPaint>(find.byType(CustomPaint))
    .map((p) => p.foregroundPainter)
    .whereType<UnderlinePainter>()
    .single
    .drawn
    .value;

/// Pumps [build] with a flag that [flip] turns on.
Future<void Function()> _pumpFlag(
  WidgetTester tester,
  Widget Function(bool on) build, {
  bool reduceMotion = false,
}) async {
  var on = false;
  late StateSetter set;
  await tester.pumpWidget(
    themed(
      StatefulBuilder(
        builder: (_, s) {
          set = s;
          return build(on);
        },
      ),
      reduceMotion: reduceMotion,
    ),
  );
  return () => set(() => on = true);
}

void main() {
  group('press-down', () {
    testWidgets('shrinks while held, returns on release', (tester) async {
      await tester.pumpWidget(
        themed(PrimaryButton(label: 'Go', onPressed: () {})),
      );
      expect(_pressScale(tester), 1);
      final g = await tester.startGesture(tester.getCenter(find.text('Go')));
      await tester.pump(kPressTimeout);
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump(const Duration(milliseconds: 200));
      expect(_pressScale(tester), MxMotion.pressScale);
      await g.up();
      await tester.pumpAndSettle();
      expect(_pressScale(tester), 1);
    });

    testWidgets('a quick tap still dips, and fires once', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        themed(PrimaryButton(label: 'Go', onPressed: () => taps++)),
      );
      await tester.tap(find.text('Go'));
      var lowest = 1.0;
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        final s = _pressScale(tester);
        if (s < lowest) lowest = s;
      }
      await tester.pumpAndSettle();
      expect(lowest, lessThan(0.98));
      expect(_pressScale(tester), 1);
      expect(taps, 1);
    });

    testWidgets('a button that disables itself on tap springs back', (
      tester,
    ) async {
      var on = true;
      await tester.pumpWidget(
        themed(
          StatefulBuilder(
            builder: (_, set) => PrimaryButton(
              label: 'Go',
              onPressed: on ? () => set(() => on = false) : null,
            ),
          ),
        ),
      );
      await tester.tap(find.text('Go'));
      await tester.pumpAndSettle();
      expect(on, isFalse);
      expect(_pressScale(tester), 1);
    });

    testWidgets('reduce motion: no scaling', (tester) async {
      await tester.pumpWidget(
        themed(
          PrimaryButton(label: 'Go', onPressed: () {}),
          reduceMotion: true,
        ),
      );
      final g = await tester.startGesture(tester.getCenter(find.text('Go')));
      await tester.pump(kPressTimeout);
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump(const Duration(milliseconds: 200));
      expect(_pressScale(tester), 1);
      await g.up();
      await tester.pumpAndSettle();
    });
  });

  group('selection hop', () {
    for (final still in [false, true]) {
      testWidgets(still ? 'reduce motion: stays put' : 'hops once and lands', (
        tester,
      ) async {
        final flip = await _pumpFlag(
          tester,
          (on) => SelectionHop(selected: on, child: const Text('Tile')),
          reduceMotion: still,
        );
        final rest = tester.getTopLeft(find.text('Tile')).dy;
        flip();
        await tester.pump();
        await tester.pump(MxMotion.hop ~/ 2);
        final mid = tester.getTopLeft(find.text('Tile')).dy;
        expect(mid, still ? rest : closeTo(rest - MxMotion.hopHeight, 0.1));
        await tester.pumpAndSettle();
        expect(tester.getTopLeft(find.text('Tile')).dy, rest);
      });
    }
  });

  group('plus to tick', () {
    for (final still in [false, true]) {
      testWidgets(
        still ? 'reduce motion: swaps at once' : 'turns, then a tick',
        (tester) async {
          final flip = await _pumpFlag(
            tester,
            (on) => AccentOutlineButton.studyList(added: on, onPressed: () {}),
            reduceMotion: still,
          );
          Iterable<MxIcons> icons() =>
              tester.widgetList<MxIcon>(find.byType(MxIcon)).map((i) => i.icon);
          expect(icons(), [MxIcons.plus]);
          flip();
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 60));
          expect(
            icons(),
            still ? [MxIcons.check] : [MxIcons.plus, MxIcons.check],
          );
          await tester.pumpAndSettle();
          expect(icons(), [MxIcons.check]);
        },
      );
    }

    testWidgets('haptic on add, none on remove', (tester) async {
      final calls = <Object?>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'HapticFeedback.vibrate') {
            calls.add(call.arguments);
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      for (final build in <Widget Function(bool, VoidCallback)>[
        (a, tap) => AddButton(added: a, onPressed: tap),
        (a, tap) => AccentOutlineButton.studyList(added: a, onPressed: tap),
      ]) {
        calls.clear();
        var added = false;
        await tester.pumpWidget(
          themed(
            StatefulBuilder(
              key: UniqueKey(),
              builder: (_, set) =>
                  build(added, () => set(() => added = !added)),
            ),
          ),
        );
        await tester.tap(find.byType(MxPressable));
        await tester.pumpAndSettle();
        expect(added, isTrue);
        expect(calls, ['HapticFeedbackType.lightImpact']);
        await tester.tap(find.byType(MxPressable));
        await tester.pumpAndSettle();
        expect(added, isFalse);
        expect(calls, hasLength(1));
      }
    });
  });

  group('underline draw', () {
    const line = DrawnUnderline(color: Colors.red, child: Text('KEY POINT'));

    testWidgets('draws from nothing to full width', (tester) async {
      await tester.pumpWidget(themed(line));
      expect(_drawn(tester), 0);
      await tester.pump();
      await tester.pump(MxMotion.underline * 0.6);
      expect(_drawn(tester), inExclusiveRange(0, 1));
      await tester.pumpAndSettle();
      expect(_drawn(tester), 1);
    });

    testWidgets('waits below the fold until scrolled into view', (
      tester,
    ) async {
      await tester.pumpWidget(
        themed(
          const SingleChildScrollView(
            child: Column(children: [SizedBox(height: 1500), line]),
          ),
        ),
      );
      await tester.pump(const Duration(seconds: 2));
      expect(_drawn(tester), 0);
      await tester.drag(
        find.byType(SingleChildScrollView),
        const Offset(0, -1500),
      );
      await tester.pumpAndSettle();
      expect(_drawn(tester), 1);
    });

    testWidgets('reduce motion: drawn at once', (tester) async {
      await tester.pumpWidget(themed(line, reduceMotion: true));
      expect(_drawn(tester), 1);
      expect(tester.hasRunningAnimations, isFalse);
    });
  });

  group('quiz option', () {
    Widget option(AnswerState s, {bool picked = false, bool dimmed = false}) =>
        AnswerMotion(
          state: s,
          picked: picked,
          dimmed: dimmed,
          child: const Text('Option'),
        );

    for (final s in [AnswerState.right, AnswerState.wrong]) {
      testWidgets('the picked option hops when ${s.name}', (tester) async {
        final flip = await _pumpFlag(
          tester,
          (on) => option(on ? s : AnswerState.idle, picked: on),
        );
        final rest = tester.getTopLeft(find.text('Option'));
        flip();
        await tester.pump();
        await tester.pump(MxMotion.hop ~/ 2);
        final up = tester.getTopLeft(find.text('Option'));
        expect(up.dy, closeTo(rest.dy - MxMotion.hopHeight, 0.1));
        await tester.pump(MxMotion.hop * 0.75);
        final after = tester.getTopLeft(find.text('Option'));
        // Only a wrong pick goes on to nudge sideways.
        expect(after.dx == rest.dx, s == AnswerState.right);
        await tester.pumpAndSettle();
        expect(tester.getTopLeft(find.text('Option')), rest);
      });
    }

    testWidgets('dims to the token; reduce motion dims at once', (
      tester,
    ) async {
      final flip = await _pumpFlag(
        tester,
        (on) => option(AnswerState.idle, dimmed: on),
        reduceMotion: true,
      );
      flip();
      await tester.pump();
      await tester.pump();
      final fade = tester.widget<FadeTransition>(
        find.descendant(
          of: find.byType(AnswerMotion),
          matching: find.byType(FadeTransition),
        ),
      );
      expect(fade.opacity.value, MxMotion.dimmed);
    });

    test('dimmed option text stays readable (3:1) in every theme', () {
      double lum(Color c) => c.computeLuminance();
      for (final v in MxThemeVariant.values) {
        final c = MxColors.of(v);
        Color over(Color fg) =>
            Color.alphaBlend(fg.withValues(alpha: MxMotion.dimmed), c.bg);
        final a = lum(over(c.text)), b = lum(over(c.surface));
        final hi = a > b ? a : b, lo = a > b ? b : a;
        expect((hi + 0.05) / (lo + 0.05), greaterThan(3), reason: v.name);
      }
    });
  });
}
