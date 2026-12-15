// Decode size for network art (APP_AUDIT P2): decode an image at the size it
// is drawn, not at the size of the original file.
import 'package:material_ui/material_ui.dart';

/// The cache dimension to pass to `CachedNetworkImage` for an image drawn
/// inside [box] on a screen with [devicePixelRatio]. Exactly one of
/// [width] and [height] is set, so the image keeps its aspect ratio.
///
/// With `BoxFit.cover` the longer side of the box is the one that decides how
/// much detail is visible for a typical landscape photo, so a portrait box
/// (the feed card) sets [height] and every other box sets [width]. Flutter
/// never decodes above the original size. An unbounded box returns null, null
/// and the image decodes at full size, as before.
@immutable
class DecodeSize {
  const DecodeSize({this.width, this.height});

  final int? width;
  final int? height;

  factory DecodeSize.of(BoxConstraints box, double devicePixelRatio) {
    final w = box.maxWidth;
    final h = box.maxHeight;
    final portrait = h.isFinite && w.isFinite && h > w;
    if (portrait) return DecodeSize(height: (h * devicePixelRatio).round());
    if (w.isFinite) return DecodeSize(width: (w * devicePixelRatio).round());
    if (h.isFinite) return DecodeSize(height: (h * devicePixelRatio).round());
    return const DecodeSize();
  }
}
