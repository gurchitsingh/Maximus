// The colours inside one topic (journey, lessons, quiz, chat): the same
// roles as the app theme, mixed from the topic's own bg and tint. Outside a
// topic the app stays neutral, so stepping into one feels like entering it.
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../util/colors.dart';
import 'tokens.dart';

MxColors topicColors(MxThemeVariant variant, Color bg, Color tint) {
  final base = MxColors.of(variant);
  // Sepia is chosen for its paper; tinting it would undo the choice.
  if (variant == MxThemeVariant.sepia) return base;
  final a = HSLColor.fromColor(bg), b = HSLColor.fromColor(tint);
  Color of(double hue, double saturation, double lightness) =>
      HSLColor.fromAHSL(1, hue, saturation, lightness).toColor();

  if (variant == MxThemeVariant.dark) {
    final s = math.min(a.saturation, 0.5);
    final page = of(a.hue, s, 0.105);
    final card = of(a.hue, s, 0.175);
    final accent = of(
      b.hue,
      math.min(b.saturation, 0.72),
      b.lightness.clamp(0.62, 0.74),
    );
    return base.copyWith(
      bg: page,
      surface: card,
      surfaceRaised: of(a.hue, s, 0.245),
      textMuted: readableTint(of(a.hue, 0.16, 0.72), card),
      accent: accent,
      accentText: readableTint(accent, card),
      accentOnLight: accent,
      accentContainer: accent.withValues(alpha: 0.2),
      onAccent: of(a.hue, s, 0.1),
      success: readableTint(base.success, card),
      error: readableTint(base.error, card),
    );
  }
  final page = of(a.hue, math.min(a.saturation, 0.34), 0.95);
  final accent = readableTint(
    of(b.hue, math.min(b.saturation, 0.62), 0.36),
    page,
  );
  return base.copyWith(
    bg: page,
    surfaceRaised: of(a.hue, math.min(a.saturation, 0.3), 0.895),
    textMuted: readableTint(of(a.hue, 0.14, 0.38), page),
    accent: accent,
    accentText: accent,
    accentOnLight: accent,
    accentContainer: accent.withValues(alpha: 0.14),
    onAccent: Colors.white,
    success: readableTint(base.success, page),
    error: readableTint(base.error, page),
  );
}
