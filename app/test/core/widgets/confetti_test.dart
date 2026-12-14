// Confetti: the 25 s topic-finished shower (uneven, gentle start, thins out,
// stops cleanly) and the short version for reduced motion.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:maximus/core/widgets/reader_widgets.dart';

import '../../helpers.dart';

const _colors = [Color(0xFFC8A15A), Color(0xFF4A90D9), Color(0xFFD94A6A)];

Widget _app({bool reduce = false, bool shower = true}) => MaterialApp(
  home: MediaQuery(
    data: MediaQueryData(disableAnimations: reduce),
    child: Scaffold(body: Confetti(shower: shower)),
  ),
);

Finder get _paint => find.descendant(
  of: find.byType(Confetti),
  matching: find.byType(CustomPaint),
);

void main() {
  group('piece plan', () {
    final pieces = buildConfettiPieces(seed: 7, shower: true, colors: _colors);

    test('every piece has left the screen by 25 s', () {
      expect(pieces.length, greaterThan(100));
      for (final p in pieces) {
        expect(p.start, greaterThanOrEqualTo(0));
        expect(p.end, lessThanOrEqualTo(25.0 + 1e-9));
      }
    });

    test('uneven: sizes, fall times, drift and spin all vary', () {
      for (final values in [
        pieces.map((p) => p.w),
        pieces.map((p) => p.fall),
        pieces.map((p) => p.drift),
        pieces.map((p) => p.spin),
        pieces.map((p) => p.start),
      ]) {
        final list = values.toList()..sort();
        expect(list.last - list.first, greaterThan(0.1));
        expect(list.toSet().length, greaterThan(pieces.length ~/ 2));
      }
    });

    test('gentle start, builds up, thins out', () {
      // Pieces starting per second in a window.
      double rate(double a, double b) =>
          pieces.where((p) => p.start >= a && p.start < b).length / (b - a);
      final first = rate(0, 4);
      final middle = rate(8, 12);
      final last = rate(17, 25);
      expect(middle, greaterThan(first * 1.5));
      expect(middle, greaterThan(last * 1.5));
    });

    test('the short plan is a 1.6 s burst', () {
      final short = buildConfettiPieces(
        seed: 7,
        shower: false,
        colors: _colors,
      );
      expect(short.length, 36);
      expect(short.every((p) => p.end <= 1.6 + 1e-9), isTrue);
    });
  });

  group('widget', () {
    testWidgets('pours for about 25 s, then stops cleanly', (tester) async {
      await tester.pumpWidget(_app());
      expect(_paint, findsOneWidget);

      await tester.pump(const Duration(seconds: 10));
      expect(_paint, findsOneWidget, reason: 'still pouring at 10 s');
      await tester.pump(const Duration(seconds: 14));
      expect(_paint, findsOneWidget, reason: 'still pouring at 24 s');

      await tester.pump(const Duration(seconds: 2));
      expect(_paint, findsNothing, reason: 'gone after 25 s');
      expect(tester.hasRunningAnimations, isFalse, reason: 'no ticker left');
    });

    testWidgets('reduced motion: short version only', (tester) async {
      await tester.pumpWidget(_app(reduce: true));
      expect(_paint, findsOneWidget);
      await tester.pump(const Duration(seconds: 2));
      expect(_paint, findsNothing);
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('default (quiz result) stays the short burst', (tester) async {
      await tester.pumpWidget(_app(shower: false));
      await tester.pump(const Duration(seconds: 2));
      expect(_paint, findsNothing);
    });

    testWidgets('celebration overlay uses the shower', (tester) async {
      await tester.pumpWidget(
        themed(
          CelebrationOverlay(
            title: 'Done',
            body: 'Well read',
            tint: const Color(0xFF4A90D9),
            offerQuiz: false,
            onQuiz: () {},
            onDismiss: () {},
          ),
        ),
      );
      expect(tester.widget<Confetti>(find.byType(Confetti)).shower, isTrue);
      await tester.pump(const Duration(seconds: 26));
      expect(tester.hasRunningAnimations, isFalse);
    });
  });
}
