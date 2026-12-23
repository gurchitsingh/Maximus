// Motion that plays once when something arrives: a rise, a pop, a number
// counting up, a picture drifting closer. With reduce motion on, each shows
// its end state at once.
import 'package:material_ui/material_ui.dart';

import '../theme/tokens.dart';

/// Runs [builder] from 0 to 1 once, after [delay].
class PlayOnce extends StatefulWidget {
  const PlayOnce({
    super.key,
    required this.builder,
    this.child,
    this.delay = Duration.zero,
    this.duration = const Duration(milliseconds: 420),
    this.curve = Curves.easeOutCubic,
  });

  final Duration delay;
  final Duration duration;
  final Curve curve;
  final Widget? child;
  final Widget Function(BuildContext context, double t, Widget? child) builder;

  @override
  State<PlayOnce> createState() => _PlayOnceState();
}

class _PlayOnceState extends State<PlayOnce>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;
  late final Animation<double> _t;

  @override
  void initState() {
    super.initState();
    final total = widget.delay + widget.duration;
    _c = AnimationController(vsync: this, duration: total);
    _t = CurvedAnimation(
      parent: _c,
      curve: Interval(
        widget.delay.inMicroseconds / total.inMicroseconds,
        1,
        curve: widget.curve,
      ),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MxMotion.reduced(context)) {
      _c.value = 1;
    } else if (_c.value == 0 && !_c.isAnimating) {
      _c.forward();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _t,
    child: widget.child,
    builder: (context, child) => widget.builder(context, _t.value, child),
  );
}

/// Rises into place while it fades in. [order] staggers a group.
class Enter extends StatelessWidget {
  const Enter({super.key, required this.child, this.order = 0, this.rise = 22});

  final int order;
  final double rise;
  final Widget child;

  @override
  Widget build(BuildContext context) => PlayOnce(
    delay: Duration(milliseconds: 70 * order),
    child: child,
    builder: (_, t, child) => Opacity(
      opacity: t,
      child: Transform.translate(
        offset: Offset(0, rise * (1 - t)),
        child: child,
      ),
    ),
  );
}

/// Grows to full size with a small overshoot, like a book put on a table.
class PopIn extends StatelessWidget {
  const PopIn({super.key, required this.child, this.order = 0});

  final int order;
  final Widget child;

  @override
  Widget build(BuildContext context) => PlayOnce(
    delay: Duration(milliseconds: 80 * order),
    duration: const Duration(milliseconds: 520),
    curve: Curves.easeOutBack,
    child: child,
    builder: (_, t, child) => Opacity(
      opacity: t.clamp(0, 1),
      child: Transform.scale(scale: 0.8 + 0.2 * t, child: child),
    ),
  );
}

/// Counts from 0 up to [value].
class CountUp extends StatelessWidget {
  const CountUp({super.key, required this.value, required this.builder});

  final int value;
  final Widget Function(BuildContext context, int n) builder;

  @override
  Widget build(BuildContext context) => PlayOnce(
    // A new number counts again.
    key: ValueKey(value),
    duration: Duration(milliseconds: value < 6 ? 500 : 800),
    builder: (context, t, _) => builder(context, (value * t).round()),
  );
}

/// A painting that drifts slowly closer, then rests.
class SlowZoom extends StatelessWidget {
  const SlowZoom({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => ClipRect(
    child: PlayOnce(
      duration: const Duration(seconds: 9),
      curve: Curves.easeOutSine,
      child: child,
      builder: (_, t, child) => Transform.scale(
        scale: 1 + 0.07 * t,
        alignment: const Alignment(0, -0.2),
        child: child,
      ),
    ),
  );
}
