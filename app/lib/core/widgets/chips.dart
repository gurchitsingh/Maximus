// Chips: suggestion (7.14), source (7.14), topic tag on art (7.17).
import 'package:material_ui/material_ui.dart';

import '../theme/tokens.dart';
import '../theme/typography.dart';
import 'buttons.dart';
import 'mx_icon.dart';

/// Suggested question chip: h48 or taller, 2 dp divider border. Null onPressed = the
/// resting/offline state (opacity 0.4, inert).
class SuggestionChip extends StatelessWidget {
  const SuggestionChip({super.key, required this.label, this.onPressed});

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final c = context.mx;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: MxSpace.minTouch),
      child: MxPressable(
        onPressed: onPressed,
        border: BorderSide(color: c.divider, width: 2),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Center(
            widthFactor: 1,
            heightFactor: 1,
            child: Text(
              label,
              maxLines: 1,
              softWrap: false,
              style: MxText.chip.copyWith(color: c.text),
            ),
          ),
        ),
      ),
    );
  }
}

/// Horizontal row of suggestion chips (gap 8, pad 8 20 4).
class SuggestionChipRow extends StatelessWidget {
  const SuggestionChipRow({
    super.key,
    required this.labels,
    required this.onSelected,
  });

  final List<String> labels;

  /// Null disables every chip.
  final ValueChanged<String>? onSelected;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
      child: Row(
        children: [
          for (final l in labels) ...[
            SuggestionChip(
              label: l,
              onPressed: onSelected == null ? null : () => onSelected!(l),
            ),
            if (l != labels.last) const SizedBox(width: 8),
          ],
        ],
      ),
    );
  }
}

/// Source chip inside an assistant bubble: "From lesson 4". A 28 dp pill
/// (taller with large text) inside a 48 dp tap area.
class SourceChip extends StatelessWidget {
  const SourceChip({super.key, required this.label, this.onPressed});

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final c = context.mx;
    return MxPressable(
      onPressed: onPressed,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: MxSpace.minTouch),
        child: Center(
          widthFactor: 1,
          heightFactor: 1,
          child: Container(
            constraints: const BoxConstraints(minHeight: 28),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: ShapeDecoration(
              shape: StadiumBorder(side: BorderSide(color: c.accentText)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                MxIcon(MxIcons.book, size: 14, color: c.accentText),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    label,
                    style: MxText.tag.copyWith(color: c.accentText),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Topic tag on feed artwork: h30 or taller, dark glass, text in the topic tint.
class TopicTag extends StatelessWidget {
  const TopicTag({super.key, required this.label, required this.tint});

  final String label;
  final Color tint;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 30),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: MxFixed.topicTagBg,
        borderRadius: BorderRadius.circular(MxRadius.navPill),
      ),
      child: Center(
        widthFactor: 1,
        heightFactor: 1,
        child: Text(
          label,
          style: MxText.feedback.copyWith(color: tint),
          maxLines: 1,
        ),
      ),
    );
  }
}
