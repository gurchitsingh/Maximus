// Reader pieces: read-aloud bar (DESIGN_SPEC 7.22) and the finish
// celebration overlay with confetti (7.21, motion 6).
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';

import '../theme/tokens.dart';
import '../theme/typography.dart';
import 'buttons.dart';
import 'mx_icon.dart';

/// Pinned under the lesson, above the topic bar. Playing shows pause (11.14).
class ReadAloudBar extends StatelessWidget {
  const ReadAloudBar({
    super.key,
    required this.playing,
    required this.meta,
    required this.onPlayPause,
    required this.onPrevious,
    required this.onNext,
    this.isLast = false,
  });

  final bool playing;

  /// "About 3 min · 1x speed".
  final String meta;
  final VoidCallback? onPlayPause;

  /// Null on the first lesson.
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;

  /// The next button finishes the topic on the last lesson.
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final c = context.mx;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 8, 12, 10),
      decoration: BoxDecoration(
        color: c.surface,
        border: Border(top: BorderSide(color: c.divider)),
      ),
      child: Row(
        children: [
          CircleIconButton(
            icon: playing ? MxIcons.pause : MxIcons.play,
            label: playing ? 'Pause reading' : 'Listen to this lesson',
            onPressed: onPlayPause,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: ExcludeSemantics(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    playing ? 'Reading aloud' : 'Listen to this lesson',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: MxText.chip.copyWith(height: 1.2, color: c.text),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    meta,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: MxText.caption.copyWith(color: c.textMuted),
                  ),
                ],
              ),
            ),
          ),
          MxIconButton(
            icon: MxIcons.chevronLeft,
            size: 22,
            label: 'Previous lesson',
            onPressed: onPrevious,
          ),
          MxIconButton(
            icon: MxIcons.chevronRight,
            size: 22,
            label: isLast ? 'Finish lesson' : 'Next lesson',
            onPressed: onNext,
          ),
        ],
      ),
    );
  }
}

/// Shows the celebration over everything. Resolves true for "Take the quiz".
Future<bool?> showCelebration({
  required BuildContext context,
  required String title,
  required String body,
  required Color tint,
  required bool offerQuiz,
}) {
  final reduced = MxMotion.reduced(context);
  return showGeneralDialog<bool>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Close',
    barrierColor: MxFixed.celebrationBackdrop,
    transitionDuration: reduced ? Duration.zero : MxMotion.fade,
    pageBuilder: (ctx, _, _) => CelebrationOverlay(
      title: title,
      body: body,
      tint: tint,
      offerQuiz: offerQuiz,
      onQuiz: () => Navigator.of(ctx).pop(true),
      onDismiss: () => Navigator.of(ctx).pop(false),
    ),
    transitionBuilder: (_, a, _, child) =>
        FadeTransition(opacity: a, child: child),
  );
}

class CelebrationOverlay extends StatelessWidget {
  const CelebrationOverlay({
    super.key,
    required this.title,
    required this.body,
    required this.tint,
    required this.offerQuiz,
    required this.onQuiz,
    required this.onDismiss,
  });

  final String title;
  final String body;
  final Color tint;
  final bool offerQuiz;
  final VoidCallback onQuiz;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    return Material(
      type: MaterialType.transparency,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // The 0.78 backdrop alone lets lesson text show through the copy;
          // a light blur keeps the spec colour and makes it readable.
          IgnorePointer(
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 6, sigmaY: 6),
              child: const SizedBox.expand(),
            ),
          ),
          // Long shower; reduced motion gets the short burst inside Confetti.
          IgnorePointer(child: Confetti(extra: tint, shower: true)),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 32,
                  vertical: 16,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Semantics(
                      header: true,
                      child: Text(
                        title,
                        textAlign: TextAlign.center,
                        style: MxText.display.copyWith(
                          color: MxFixed.textOnArt,
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      body,
                      textAlign: TextAlign.center,
                      style: MxText.bodyL.copyWith(
                        color: MxFixed.celebrationBody,
                      ),
                    ),
                    const SizedBox(height: 22),
                    if (offerQuiz) ...[
                      TintButton(
                        label: 'Take the quiz',
                        tint: tint,
                        icon: null,
                        onPressed: onQuiz,
                      ),
                      const SizedBox(height: 8),
                    ],
                    ConstrainedBox(
                      constraints: const BoxConstraints(
                        minHeight: 52,
                        minWidth: double.infinity,
                      ),
                      child: MxPressable(
                        onPressed: onDismiss,
                        border: const BorderSide(
                          color: MxFixed.artOutline,
                          width: 2,
                        ),
                        overlay: MxFixed.textOnArt.withValues(alpha: 0.08),
                        child: Center(
                          heightFactor: 1,
                          child: Text(
                            offerQuiz ? 'Not now' : 'Done',
                            style: MxText.buttonM.copyWith(
                              color: MxFixed.textOnArt,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// One confetti piece. Times are in seconds from the start of the effect.
@visibleForTesting
class ConfettiPiece {
  const ConfettiPiece({
    required this.x,
    required this.start,
    required this.fall,
    required this.drift,
    required this.swayAmp,
    required this.swayFreq,
    required this.swayPhase,
    required this.spin,
    required this.flip,
    required this.w,
    required this.h,
    required this.color,
  });

  /// Start column (0..1 of the width), sideways drift over the fall (width
  /// fraction), sway amplitude (width fraction) and speed (radians per fall).
  final double x, drift, swayAmp, swayFreq, swayPhase;

  /// When it leaves the top, and how long it takes to reach the bottom.
  final double start, fall;

  /// Rotation (radians over the fall) and edge-on flutter (radians).
  final double spin, flip;
  final double w, h;
  final Color color;

  double get end => start + fall;
}

/// Length of the long shower on the topic-finished screen.
const kConfettiShower = Duration(seconds: 25);

/// The short burst, also used for reduced motion and the quiz result.
const kConfettiBurst = Duration(milliseconds: 1600);

/// Builds the pieces. The shower starts gently, peaks around 40 percent of the
/// way, thins out, and every piece has left the screen by the end.
@visibleForTesting
List<ConfettiPiece> buildConfettiPieces({
  required int seed,
  required bool shower,
  required List<Color> colors,
}) {
  final r = math.Random(seed);
  final total =
      (shower ? kConfettiShower : kConfettiBurst).inMilliseconds / 1000.0;
  final count = shower ? 150 : 36;
  const mode = 0.4;
  return List.generate(count, (i) {
    final size = shower ? 0.6 + r.nextDouble() * 0.9 : 1.0;
    // Each piece has its own fall time: slow and big, or fast and small.
    final fall = shower ? 3.5 + r.nextDouble() * 5.5 : 1.2;
    final room = total - fall;
    // Triangular spread: no pieces right at the start, most near the peak,
    // few at the end.
    final u = r.nextDouble();
    final tri = u < mode
        ? math.sqrt(u * mode)
        : 1 - math.sqrt((1 - u) * (1 - mode));
    final start = shower ? tri * room : r.nextDouble() * 0.4;
    return ConfettiPiece(
      x: r.nextDouble(),
      start: start,
      fall: fall,
      drift: (r.nextDouble() - 0.5) * (shower ? 0.3 : 0.18),
      swayAmp: shower ? r.nextDouble() * 0.03 : 0,
      swayFreq: 2 + r.nextDouble() * 5,
      swayPhase: r.nextDouble() * math.pi * 2,
      spin: (r.nextDouble() - 0.5) * (shower ? 14 : 8) * (fall / 6),
      flip: shower ? 2 + r.nextDouble() * 10 : 0,
      w: (6 + r.nextDouble() * 6) * size,
      h: (10 + r.nextDouble() * 8) * size,
      color: colors[i % colors.length],
    );
  });
}

/// Confetti in bronze and poster tints. By default a 1.6 s burst of 36 pieces.
/// With [shower] it pours for 25 s, unevenly (gentle start, building, thinning
/// out), unless the system asks for reduced motion, which keeps the burst.
class Confetti extends StatefulWidget {
  const Confetti({super.key, this.extra, this.seed = 7, this.shower = false});

  /// The topic tint, mixed in with the fixed confetti colours.
  final Color? extra;
  final int seed;
  final bool shower;

  @override
  State<Confetti> createState() => _ConfettiState();
}

class _ConfettiState extends State<Confetti>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this);
  List<ConfettiPiece> _pieces = const [];
  double _seconds = 0;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    // Decided once: reduced motion keeps the short version only.
    final shower = widget.shower && !MxMotion.reduced(context);
    final d = shower ? kConfettiShower : kConfettiBurst;
    _seconds = d.inMilliseconds / 1000.0;
    _pieces = buildConfettiPieces(
      seed: widget.seed,
      shower: shower,
      colors: [...MxFixed.confetti, ?widget.extra],
    );
    _c.duration = d;
    _c.forward();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // The painter repaints off the controller: no widget rebuild per frame.
    return ListenableBuilder(
      listenable: _c.view,
      builder: (_, _) => _c.isCompleted
          ? const SizedBox.expand()
          : RepaintBoundary(
              child: CustomPaint(
                size: Size.infinite,
                painter: _ConfettiPainter(_pieces, _c, _seconds),
              ),
            ),
    );
  }
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.pieces, this.progress, this.seconds)
    : super(repaint: progress);
  final List<ConfettiPiece> pieces;
  final Animation<double> progress;
  final double seconds;

  @override
  void paint(Canvas canvas, Size size) {
    final now = progress.value * seconds;
    final paint = Paint();
    for (final p in pieces) {
      if (now < p.start) continue;
      final local = (now - p.start) / p.fall;
      if (local >= 1) continue;
      final y = -20 + local * (size.height + 50);
      final sway = p.swayAmp * math.sin(p.swayPhase + p.swayFreq * local);
      final x = (p.x + p.drift * local + sway) * size.width;
      // Edge-on flutter: the piece narrows and widens as it turns.
      final w = p.flip == 0
          ? p.w
          : p.w * (0.25 + 0.75 * math.cos(p.flip * local).abs());
      paint.color = p.color;
      canvas
        ..save()
        ..translate(x, y)
        ..rotate(p.spin * local)
        ..drawRect(
          Rect.fromCenter(center: Offset.zero, width: w, height: p.h),
          paint,
        )
        ..restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) =>
      old.pieces != pieces || old.seconds != seconds;
}
