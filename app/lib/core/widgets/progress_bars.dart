// Progress bars (DESIGN_SPEC 7.7).
import 'package:material_ui/material_ui.dart';

import '../theme/tokens.dart';

/// Thin bar h6 r3 (rows, resume card). [quiz] = h8 r4 accent fill.
class MxProgressBar extends StatelessWidget {
  const MxProgressBar({
    super.key,
    required this.value,
    this.fill,
    this.track,
    this.quiz = false,
    this.from = 0,
  });

  /// 0..1.
  final double value;

  /// Where the bar starts to fill from when it first shows.
  final double from;

  /// Defaults to accent. Topic rows pass the topic tint.
  final Color? fill;

  /// Defaults to surfaceRaised. On artwork pass MxFixed.artTrack.
  final Color? track;
  final bool quiz;

  @override
  Widget build(BuildContext context) {
    final c = context.mx;
    final h = quiz ? 8.0 : 6.0;
    final r = BorderRadius.circular(quiz ? MxRadius.quizBar : MxRadius.bar);
    return Semantics(
      value: '${(value.clamp(0, 1) * 100).round()}%',
      child: Container(
        height: h,
        decoration: BoxDecoration(
          color: track ?? c.surfaceRaised,
          borderRadius: r,
        ),
        alignment: Alignment.centerLeft,
        child: TweenAnimationBuilder(
          tween: Tween(begin: from, end: value.clamp(0, 1).toDouble()),
          duration: MxMotion.reduced(context)
              ? Duration.zero
              : MxMotion.barFill,
          curve: Curves.easeOutCubic,
          builder: (_, v, child) => FractionallySizedBox(
            widthFactor: v,
            heightFactor: 1,
            child: child,
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: fill ?? c.accentOnLight,
              borderRadius: r,
            ),
          ),
        ),
      ),
    );
  }
}

/// Onboarding step bar: [count] segments filled up to [current], which is
/// the long one.
class StepBar extends StatelessWidget {
  const StepBar({super.key, required this.current, this.count = 4});

  /// 1-based step.
  final int current;
  final int count;

  @override
  Widget build(BuildContext context) {
    final c = context.mx;
    return Semantics(
      container: true,
      label: 'Step $current of $count',
      child: Row(
        children: [
          for (var i = 1; i <= count; i++) ...[
            Expanded(
              flex: i == current ? 4 : 1,
              child: Container(
                height: 6,
                decoration: BoxDecoration(
                  color: i <= current ? c.accentOnLight : c.surfaceRaised,
                  borderRadius: BorderRadius.circular(MxRadius.bar),
                ),
              ),
            ),
            if (i < count) const SizedBox(width: 6),
          ],
        ],
      ),
    );
  }
}

/// Where you are in a lesson: one segment per page and one for its idea card.
/// The current one is wide.
class PagesBar extends StatelessWidget {
  const PagesBar({super.key, required this.page, required this.count});

  /// 0-based.
  final int page;

  /// Pages of text; the idea card adds one more segment.
  final int count;

  @override
  Widget build(BuildContext context) {
    final c = context.mx;
    final moved = MxMotion.reduced(context)
        ? Duration.zero
        : const Duration(milliseconds: 300);
    return Semantics(
      container: true,
      liveRegion: true,
      label: 'Page ${page + 1} of $count',
      child: LayoutBuilder(
        builder: (context, box) {
          final n = count + 1;
          final unit = (box.maxWidth - 5 * (n - 1)) / (n + 3);
          return Row(
            spacing: 5,
            children: [
              for (var i = 0; i < n; i++)
                AnimatedContainer(
                  duration: moved,
                  curve: MxMotion.standard,
                  width: i == page ? unit * 4 : unit,
                  height: 5,
                  decoration: BoxDecoration(
                    color: i <= page ? c.accentOnLight : c.surfaceRaised,
                    borderRadius: BorderRadius.circular(MxRadius.bar),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// Reader lesson bar: one segment per lesson. Done = tint, current = half
/// tint (hard stop), future = surfaceRaised.
class LessonSegments extends StatelessWidget {
  const LessonSegments({
    super.key,
    required this.count,
    required this.current,
    required this.tint,
    this.done,
  });

  final int count;

  /// 1-based indices of completed lessons. Null = every lesson before the
  /// current one counts as done (the design's linear reading).
  final Set<int>? done;

  /// 1-based current lesson.
  final int current;
  final Color tint;

  @override
  Widget build(BuildContext context) {
    final track = context.mx.surfaceRaised;
    return Semantics(
      label: 'Lesson $current of $count',
      child: Row(
        children: [
          for (var i = 1; i <= count; i++) ...[
            Expanded(
              child: Container(
                height: 6,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(MxRadius.bar),
                  color: i == current
                      ? null
                      : ((done?.contains(i) ?? i < current) ? tint : track),
                  gradient: i == current
                      ? LinearGradient(
                          colors: [tint, tint, track, track],
                          stops: const [0, 0.5, 0.5, 1],
                        )
                      : null,
                ),
              ),
            ),
            if (i < count) const SizedBox(width: 6),
          ],
        ],
      ),
    );
  }
}
