// Marky the bookmark, the app's guide. Each pose is a looping picture; with
// reduce motion on, its still frame is shown instead.
import 'package:material_ui/material_ui.dart';

import '../theme/tokens.dart';

enum MarkyPose {
  hello,
  asking,
  thinking,
  watching,
  nod,
  happy,
  cheer,
  worried,
  closed,
}

class Marky extends StatelessWidget {
  const Marky(this.pose, {super.key, this.height = 160});

  final MarkyPose pose;
  final double height;

  /// Width over height of every pose picture (356 x 400).
  static const aspect = 356 / 400;

  @override
  Widget build(BuildContext context) {
    final still = MxMotion.reduced(context) ? '-still' : '';
    return Image.asset(
      'assets/marky/${pose.name}$still.webp',
      height: height,
      width: height * aspect,
      fit: BoxFit.contain,
      gaplessPlayback: true,
      excludeFromSemantics: true,
      // A missing picture leaves its space empty, never an error box.
      errorBuilder: (_, _, _) =>
          SizedBox(height: height, width: height * aspect),
    );
  }
}

/// Marky with his words beside him: small on the left, the bubble's tail
/// pointing at him. Quiz questions and onboarding use it, so he is part of
/// the card rather than a picture on the page.
class MarkySays extends StatelessWidget {
  const MarkySays(
    this.pose, {
    super.key,
    required this.child,
    this.height = 92,
    this.color,
  });

  final MarkyPose pose;
  final double height;

  /// The bubble; defaults to the card colour.
  final Color? color;
  final Widget child;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.end,
    children: [
      Marky(pose, height: height),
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
