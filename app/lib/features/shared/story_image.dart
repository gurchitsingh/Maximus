// The picture behind a leader card or a Meanwhile place, from its reference:
// `leader:<id>` a portrait, `scene:<name>` a bundled scene, `topic:<id>` the
// topic's poster. A missing picture shows the plain surface, never an error.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/tokens.dart';
import '../../core/widgets/widgets.dart';
import '../../data/providers.dart';
import 'title_visuals.dart';

class StoryImage extends ConsumerWidget {
  const StoryImage(
    this.reference, {
    super.key,
    this.alignment = const Alignment(0, -0.6),
  });

  final String reference;
  final Alignment alignment;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final blank = ColoredBox(color: context.mx.surfaceRaised);
    final at = reference.indexOf(':');
    if (at < 0) return blank;
    final name = reference.substring(at + 1);
    switch (reference.substring(0, at)) {
      case ('leader' || 'scene') && final kind:
        return Image.asset(
          kind == 'leader'
              ? 'assets/leaders/$name.webp'
              : 'assets/leader_scenes/$name.webp',
          fit: BoxFit.cover,
          alignment: alignment,
          excludeFromSemantics: true,
          errorBuilder: (_, _, _) => blank,
        );
      case 'topic':
        final catalogue = ref.watch(catalogueProvider).value;
        final title = catalogue?.title(name);
        return catalogue == null || title == null
            ? blank
            : TitleArt(
                data: titleArt(title, catalogue.image, crop: PosterCrop.poster),
              );
      default:
        return blank;
    }
  }
}
