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
