// Max, the young time traveller who guides the app. Twelve drawn poses, each
// with its own way of moving; with reduce motion on he holds still.
import 'package:material_ui/material_ui.dart';

import '../theme/tokens.dart';

/// One moment of a movement: sideways and up in points of a 300 tall Max,
/// stretch, and tilt in degrees.
class _Key {
  const _Key([this.x = 0, this.y = 0, this.sx = 1, this.sy = 1, this.tilt = 0]);

  final double x;
  final double y;
  final double sx;
  final double sy;
  final double tilt;

  static _Key between(_Key a, _Key b, double t) => _Key(
    a.x + (b.x - a.x) * t,
    a.y + (b.y - a.y) * t,
    a.sx + (b.sx - a.sx) * t,
    a.sy + (b.sy - a.sy) * t,
    a.tilt + (b.tilt - a.tilt) * t,
  );
}

/// [loops] null = for as long as he is on screen.
enum MaxPose {
  wave(900, 3, [_Key(), _Key(0, -6, 1, 1, -5), _Key(0, 0, 1, 1, 5), _Key()]),
  think(2600, null, [_Key(), _Key(0, 0, 1, 1.015, -4), _Key()]),
  read(3000, null, [_Key(), _Key(0, -4, 1, 1, 2), _Key()]),
  search(2400, null, [
    _Key(-18, 0, 1, 1, -4),
    _Key(18, 0, 1, 1, 4),
    _Key(-18, 0, 1, 1, -4),
  ]),
  surprised(800, 1, [
    _Key(),
    _Key(0, -30, 0.92, 1.1),
    _Key(0, 0, 1.1, 0.9),
    _Key(-8),
    _Key(8),
    _Key(-5),
    _Key(),
  ]),
  note(900, 4, [
    _Key(),
    _Key(0, 2, 1, 0.99, 1.5),
    _Key(),
    _Key(0, 2, 1, 0.99, -1),
    _Key(),
  ]),
  cheer(750, 3, [
    _Key(),
    _Key(0, 2, 1.06, 0.93),
    _Key(0, -34, 0.95, 1.06, -5),
    _Key(0, 0, 1.05, 0.95),
    _Key(),
  ]),
  shrug(1400, 1, [
    _Key(),
    _Key(0, -10, 1.03, 0.98, -6),
    _Key(0, -10, 1.03, 0.98, 6),
    _Key(),
  ]),
  celebrate(1000, 4, [
    _Key(),
    _Key(0, 6, 1.1, 0.88),
    _Key(0, -44, 0.92, 1.1, -8),
    _Key(0, -48, 1, 1, 8),
    _Key(0, 0, 1.08, 0.92),
    _Key(),
  ]),
  point(700, 3, [
    _Key(-30, 0, 1, 1, -3),
    _Key(12, -8, 1.02, 0.98, 4),
    _Key(),
  ]),
  sleep(3200, null, [_Key(), _Key(0, 3, 1.02, 0.965), _Key()]),
  wait(1600, null, [
    _Key(0, 0, 1, 1, -3),
    _Key(0, 0, 1, 1, 3),
    _Key(0, 0, 1, 1, -3),
  ]);

  const MaxPose(this._ms, this._loops, this._keys);

  final int _ms;
  final int? _loops;
  final List<_Key> _keys;

  _Key _at(double t) {
    final at = t * (_keys.length - 1);
    final i = at.floor().clamp(0, _keys.length - 2);
    return _Key.between(
      _keys[i],
      _keys[i + 1],
      Curves.easeInOut.transform((at - i).clamp(0, 1)),
    );
  }
}

class Max extends StatefulWidget {
  const Max(this.pose, {super.key, this.height = 160});

  final MaxPose pose;
  final double height;

  /// Width over height of every pose picture.
  static const aspect = 360 / 404;

  @override
  State<Max> createState() => _MaxState();
}

class _MaxState extends State<Max> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this);
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MxMotion.reduced(context)) {
      _c.stop();
    } else if (!_started) {
      _play();
    }
  }

  @override
  void didUpdateWidget(Max old) {
    super.didUpdateWidget(old);
    if (old.pose != widget.pose && !MxMotion.reduced(context)) _play();
  }

  void _play() {
    _started = true;
    _c.duration = Duration(milliseconds: widget.pose._ms);
    _c.value = 0;
    if (widget.pose._loops case final n?) {
      _c.repeat(count: n);
    } else {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final h = widget.height;
    final w = h * Max.aspect;
    final picture = Image.asset(
      'assets/max/${widget.pose.name}.webp',
      height: h,
      width: w,
      fit: BoxFit.contain,
      gaplessPlayback: true,
      // Large pictures shown small: smooth, not jagged.
      filterQuality: FilterQuality.medium,
      excludeFromSemantics: true,
      // A missing picture leaves its space empty, never an error box.
      errorBuilder: (_, _, _) => SizedBox(height: h, width: w),
    );
    return AnimatedBuilder(
      animation: _c,
      child: picture,
      builder: (_, child) {
        final k = _c.isAnimating ? widget.pose._at(_c.value) : const _Key();
        final unit = h / 300;
        return Transform(
          // He moves from his feet.
          alignment: const Alignment(0, 0.9),
          transform: Matrix4.translationValues(k.x * unit, k.y * unit, 0)
            ..rotateZ(k.tilt * 0.0174533)
            ..multiply(Matrix4.diagonal3Values(k.sx, k.sy, 1)),
          child: child,
        );
      },
    );
  }
}

/// Max with his words beside him: small on the left, the bubble's tail
/// pointing at him. Quiz questions and onboarding use it, so he is part of
/// the card rather than a picture on the page.
class MaxSays extends StatelessWidget {
  const MaxSays(
    this.pose, {
    super.key,
    required this.child,
    this.height = 92,
    this.color,
  });

  final MaxPose pose;
  final double height;

  /// The bubble; defaults to the card colour.
  final Color? color;
  final Widget child;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.end,
    children: [
      Max(pose, height: height),
      const SizedBox(width: 4),
      Expanded(
        child: CustomPaint(
          painter: _BubblePainter(color ?? context.mx.surface),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: height),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                18 + _BubblePainter.tail,
                16,
                18,
                16,
              ),
              child: Align(
                alignment: Alignment.centerLeft,
                heightFactor: 1,
                child: child,
              ),
            ),
          ),
        ),
      ),
    ],
  );
}

class _BubblePainter extends CustomPainter {
  _BubblePainter(this.color);

  final Color color;
  static const tail = 9.0;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    canvas.drawRRect(
      RRect.fromLTRBR(
        tail,
        0,
        size.width,
        size.height,
        const Radius.circular(22),
      ),
      paint,
    );
    final y = size.height - 38;
    canvas.drawPath(
      Path()
        ..moveTo(tail + 1, y - 11)
        ..lineTo(1.5, y - 2)
        ..quadraticBezierTo(0, y, 1.5, y + 2)
        ..lineTo(tail + 1, y + 11)
        ..close(),
      paint,
    );
  }

  @override
  bool shouldRepaint(_BubblePainter old) => old.color != color;
}
