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

/// What Marky says: a rounded card with a tail pointing down at him.
class SpeechBubble extends StatelessWidget {
  const SpeechBubble({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _BubblePainter(context.mx.surface),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
      child: child,
    ),
  );
}

class _BubblePainter extends CustomPainter {
  _BubblePainter(this.color);

  final Color color;
  static const _tail = 12.0;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    final foot = size.height - _tail;
    canvas.drawRRect(
      RRect.fromLTRBR(0, 0, size.width, foot, const Radius.circular(24)),
      paint,
    );
    final x = size.width / 2;
    canvas.drawPath(
      Path()
        ..moveTo(x - 14, foot - 1)
        ..lineTo(x - 3, size.height - 2)
        ..quadraticBezierTo(x, size.height, x + 3, size.height - 2)
        ..lineTo(x + 14, foot - 1)
        ..close(),
      paint,
    );
  }

  @override
  bool shouldRepaint(_BubblePainter old) => old.color != color;
}
