// Loading placeholder for the Feed: the shape of one fact card (art block,
// kicker, headline lines, action column) in pulsing surfaceRaised blocks.
// Shown until the first deck is dealt, instead of a lone spinner.
import 'package:material_ui/material_ui.dart';

import '../../core/theme/tokens.dart';
import '../../core/widgets/widgets.dart';

class FeedSkeleton extends StatelessWidget {
  const FeedSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Loading your feed',
      liveRegion: true,
      child: ExcludeSemantics(
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              MxSpace.gutter,
              MxSpace.gutter,
              MxSpace.gutter,
              24,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Expanded(
                  child: Skeleton(height: double.infinity, radius: 24),
                ),
                const SizedBox(height: 20),
                const Skeleton(width: 96, height: 14),
                const SizedBox(height: 14),
                const Skeleton(height: 22),
                const SizedBox(height: 10),
                FractionallySizedBox(
                  widthFactor: 0.7,
                  child: const Skeleton(height: 22),
                ),
                const SizedBox(height: 20),
                const Skeleton(height: MxSpace.minTouch, radius: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
