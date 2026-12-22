// Touch feedback, one named call per moment. Plain impacts, not the newer
// success and error patterns, because those need Android 11. The OS decides
// whether to play them (the "touch feedback" setting), so reduce motion,
// which is about movement on screen, does not turn them off.
import 'dart:async';

import 'package:flutter/services.dart';

abstract final class MxHaptics {
  /// A tile picked or cleared in onboarding.
  static void pick() => unawaited(HapticFeedback.selectionClick());

  /// A quiz answer: light when right, firmer when wrong.
  static void answer({required bool right}) => unawaited(
    right ? HapticFeedback.lightImpact() : HapticFeedback.mediumImpact(),
  );

  /// A title added to the study list (not when it is removed).
  static void added() => unawaited(HapticFeedback.lightImpact());

  /// A lesson read to its end.
  static void lessonDone() => unawaited(HapticFeedback.heavyImpact());
}
