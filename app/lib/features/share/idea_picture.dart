// The picture of one idea: the topic's poster, the idea and the logo. Laid
// out at 270 x 360 and drawn at four times that, so the PNG is 1080 x 1440.
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/typography.dart';
import '../../core/widgets/widgets.dart';
import '../../core/util/colors.dart';
import '../ideas/ideas.dart';

const ideaPictureSize = Size(270, 360);
const _scale = 4.0;
const _gold = Color(0xFFD9AE63);
const _white = Color(0xFFFFFFFF);

/// The evening poster; a title without one gets its flat colour.
AssetImage ideaPosterImage(Idea idea) =>
    AssetImage('assets/posters/${idea.title.id}.evening.webp');

class IdeaPicture extends StatelessWidget {
  const IdeaPicture({super.key, required this.idea});

  final Idea idea;

  @override
  Widget build(BuildContext context) {
    const style = TextStyle(
      fontFamily: MxFonts.lexend,
      color: _white,
      fontWeight: FontWeight.w700,
      decoration: TextDecoration.none,
    );
    // The same picture whatever the phone's text size.
    return MediaQuery.withNoTextScaling(
      child: SizedBox.fromSize(
        size: ideaPictureSize,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ColoredBox(color: hexColor(idea.title.bg)),
            Image(
              image: ideaPosterImage(idea),
              fit: BoxFit.cover,
              excludeFromSemantics: true,
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
            ),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: [0.2, 0.78],
                  colors: [Color(0x1A000000), Color(0xE0000000)],
                ),
              ),
            ),
            Positioned(
              left: 20,
              right: 20,
              top: 24,
              bottom: 52,
              // A long idea shrinks to fit rather than being cut.
              child: LayoutBuilder(
                builder: (_, box) => Align(
                  alignment: Alignment.bottomLeft,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.bottomLeft,
                    child: SizedBox(
                      width: box.maxWidth,
                      child: Text(
                        idea.text,
                        style: style.copyWith(fontSize: 18, height: 1.35),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              left: 20,
              bottom: 18,
              child: Row(
                spacing: 7,
                children: [
                  const MxLogo(size: 19, color: _gold),
                  Text(kAppName, style: style.copyWith(fontSize: 13)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The PNG of the picture inside the [RepaintBoundary] at [boundary].
Future<Uint8List> renderIdeaPicture(GlobalKey boundary) async {
  final box =
      boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final image = await box.toImage(pixelRatio: _scale);
  try {
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    return data!.buffer.asUint8List();
  } finally {
    image.dispose();
  }
}
