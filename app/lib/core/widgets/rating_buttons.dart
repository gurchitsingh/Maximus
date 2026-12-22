// Rating row on the title sheet: three labelled circles and a note below.
import 'package:material_ui/material_ui.dart';

import '../theme/tokens.dart';
import '../theme/typography.dart';
import 'buttons.dart';
import 'mx_icon.dart';

/// Matches the drift `ratings` values: 2, 1, -1. An older 0 ("okay") reads as
/// not rated.
enum Rating {
  love(2, MxIcons.heart, 'Love it', 'Noted. Much more like this.'),
  up(1, MxIcons.thumbsUp, 'Like it', 'Noted. Similar topics move up.'),
  down(
    -1,
    MxIcons.thumbsDown,
    'Dislike',
    'Noted. You will see less like this.',
  );

  const Rating(this.value, this.icon, this.label, this.note);
  final int value;

  static Rating? of(int? value) {
    for (final r in values) {
      if (r.value == value) return r;
    }
    return null;
  }

  final MxIcons icon;
  final String label;
  final String note;

  static const unratedNote = 'How does it look?';
}

class RatingButtons extends StatelessWidget {
  const RatingButtons({
    super.key,
    required this.value,
    required this.onChanged,
    this.showNote = true,
  });

  /// Single choice per title; null = not rated yet.
  final Rating? value;

  /// Tapping the selected rating again clears it (passes null).
  final ValueChanged<Rating?>? onChanged;
  final bool showNote;

  @override
  Widget build(BuildContext context) {
    final c = context.mx;
    return Column(
      children: [
        Row(
          children: [
            for (final r in Rating.values)
              Expanded(
                child: Column(
                  children: [
                    _RatingCircle(
                      rating: r,
                      selected: value == r,
                      onTap: onChanged == null
                          ? null
                          : () => onChanged!(value == r ? null : r),
                    ),
                    const SizedBox(height: 8),
                    ExcludeSemantics(
                      child: Text(
                        r.label,
                        maxLines: 1,
                        style: MxText.sub.copyWith(
                          color: value == r ? c.text : c.textMuted,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
        if (showNote) ...[
          const SizedBox(height: 12),
          AnimatedSwitcher(
            duration: MxMotion.reduced(context) ? Duration.zero : MxMotion.fade,
            child: Text(
              value?.note ?? Rating.unratedNote,
              key: ValueKey(value),
              textAlign: TextAlign.center,
              style: MxText.sub.copyWith(
                fontWeight: FontWeight.w400,
                color: c.textMuted,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _RatingCircle extends StatelessWidget {
  const _RatingCircle({
    required this.rating,
    required this.selected,
    required this.onTap,
  });

  final Rating rating;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.mx;
    final reduced = MxMotion.reduced(context);
    return AnimatedScale(
      scale: selected && !reduced ? MxMotion.ratingScale : 1,
      duration: MxMotion.ratingSelect,
      curve: MxMotion.standard,
      child: SizedBox.square(
        dimension: 52,
        child: MxPressable(
          onPressed: onTap,
          semanticLabel: rating.label,
          selected: selected,
          fill: selected ? c.accent : null,
          border: BorderSide(
            color: selected ? c.accentOnLight : c.divider,
            width: 2,
          ),
          child: Center(
            child: MxIcon(
              rating.icon,
              size: 24,
              color: selected ? c.onAccent : c.text,
            ),
          ),
        ),
      ),
    );
  }
}
