// The four micro-interactions: press-down on buttons, selection hop on
// tiles, plus-to-tick on the study list and the underline that draws itself
// under "Key point". With reduce motion on, each shows its end state at once.
// (The quiz option hop lives in AnswerMotion, next to its wrong-answer nudge.)
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:material_ui/material_ui.dart';

import '../theme/tokens.dart';
import 'mx_icon.dart';

/// Shrinks [child] a little while [pressed]. A quick tap still plays the
/// whole dip, so the button never feels dead: [pressed] is listened to, not
/// rebuilt from, because a tap can go down and up within one frame.
class PressDown extends StatefulWidget {
  const PressDown({super.key, required this.pressed, required this.child});

  final ValueListenable<bool> pressed;
  final Widget child;

  @override
  State<PressDown> createState() => _PressDownState();
}

class _PressDownState extends State<PressDown>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _c =
        AnimationController(
          vsync: this,
          duration: MxMotion.pressDown,
          reverseDuration: MxMotion.pressUp,
        )..addStatusListener((s) {
          if (s == AnimationStatus.completed && !widget.pressed.value) {
            _c.reverse();
          }
        });
    _scale = _c.drive(
      Tween(
        begin: 1.0,
        end: MxMotion.pressScale,
      ).chain(CurveTween(curve: MxMotion.standard)),
    );
    widget.pressed.addListener(_onPressed);
  }

  void _onPressed() {
    if (widget.pressed.value) {
      if (!MxMotion.reduced(context)) _c.forward();
    } else if (_c.isCompleted) {
      _c.reverse();
    }
  }

  @override
  void didUpdateWidget(PressDown old) {
    super.didUpdateWidget(old);
    if (old.pressed == widget.pressed) return;
    old.pressed.removeListener(_onPressed);
    widget.pressed.addListener(_onPressed);
  }

  @override
  void dispose() {
    widget.pressed.removeListener(_onPressed);
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      ScaleTransition(scale: _scale, child: widget.child);
}

/// Hops [child] up once each time [selected] turns true.
class SelectionHop extends StatefulWidget {
  const SelectionHop({super.key, required this.selected, required this.child});

  final bool selected;
  final Widget child;

  /// Vertical offset of a hop at [t] (0 to 1). Shared with the quiz options.
  static double offsetAt(double t) =>
      -MxMotion.hopHeight * math.sin(math.pi * t);

  @override
  State<SelectionHop> createState() => _SelectionHopState();
}

class _SelectionHopState extends State<SelectionHop>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this, duration: MxMotion.hop);
  }

  @override
  void didUpdateWidget(SelectionHop old) {
    super.didUpdateWidget(old);
    if (!old.selected && widget.selected && !MxMotion.reduced(context)) {
      _c.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    child: widget.child,
    builder: (_, child) => Transform.translate(
      offset: _c.isAnimating
          ? Offset(0, SelectionHop.offsetAt(_c.value))
          : Offset.zero,
      child: child,
    ),
  );
}

/// The study list icon: a plus that turns into a tick.
class PlusTick extends StatelessWidget {
  const PlusTick({
    super.key,
    required this.added,
    required this.size,
    required this.color,
  });

  final bool added;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final icon = added ? MxIcons.check : MxIcons.plus;
    return AnimatedSwitcher(
      duration: MxMotion.reduced(context) ? Duration.zero : MxMotion.plusTick,
      switchInCurve: Curves.easeOutBack,
      switchOutCurve: Curves.easeIn,
      transitionBuilder: (w, a) => RotationTransition(
        turns: Tween(begin: -0.25, end: 0.0).animate(a),
        child: ScaleTransition(scale: a, child: w),
      ),
      child: MxIcon(icon, key: ValueKey(icon), size: size, color: color),
    );
  }
}

/// Draws a line under [child] from left to right, once, when it is on
/// screen. A label below the fold waits until it is scrolled into view.
class DrawnUnderline extends StatefulWidget {
  const DrawnUnderline({super.key, required this.color, required this.child});

  final Color color;
  final Widget child;

  @override
  State<DrawnUnderline> createState() => _DrawnUnderlineState();
}

class _DrawnUnderlineState extends State<DrawnUnderline>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;
  late final Animation<double> _drawn;
  ScrollableState? _scrollable;
  ScrollPosition? _position;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this, duration: MxMotion.underline);
    // A short wait first, so it does not run while the page still slides in.
    _drawn = _c.drive(
      CurveTween(curve: const Interval(0.35, 1, curve: Curves.easeOutCubic)),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _position?.removeListener(_startIfVisible);
    _position = null;
    if (MxMotion.reduced(context)) {
      _c.value = 1;
      return;
    }
    if (_c.value > 0 || _c.isAnimating) return;
    _scrollable = Scrollable.maybeOf(context);
    _position = _scrollable?.position?..addListener(_startIfVisible);
    WidgetsBinding.instance.addPostFrameCallback((_) => _startIfVisible());
  }

  void _startIfVisible() {
    if (!mounted || _c.value > 0 || _c.isAnimating) return;
    final box = context.findRenderObject();
    final view = _scrollable?.context.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return;
    if (view is RenderBox && view.hasSize) {
      final bottom = box.localToGlobal(
        Offset(0, box.size.height),
        ancestor: view,
      );
      if (bottom.dy > view.size.height) return;
    }
    _position?.removeListener(_startIfVisible);
    _position = null;
    _c.forward();
  }

  @override
  void dispose() {
    _position?.removeListener(_startIfVisible);
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(
    foregroundPainter: UnderlinePainter(_drawn, widget.color),
    child: Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: widget.child,
    ),
  );
}

@visibleForTesting
class UnderlinePainter extends CustomPainter {
  UnderlinePainter(this.drawn, this.color) : super(repaint: drawn);

  /// 0 (nothing) to 1 (the full width).
  final Animation<double> drawn;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width * drawn.value;
    if (w <= 0) return;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(0, size.height - 2, w, 2),
        const Radius.circular(1),
      ),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(UnderlinePainter old) =>
      old.color != color || old.drawn != drawn;
}
