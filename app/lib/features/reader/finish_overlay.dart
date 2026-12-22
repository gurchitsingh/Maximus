// Topic finished screen (FLOW 5): shown after the last lesson when every
// lesson is read. Offers the final test (never forces it), Read again and,
// under it, the journey map. Reuses the shared Confetti, which keeps the
// short burst under reduced motion.
import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';

import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../../core/widgets/widgets.dart';

enum FinishChoice { finalTest, readAgain, journey }

/// Resolves to the chosen action, or null for Not now / tap outside.
Future<FinishChoice?> showFinish({
  required BuildContext context,
  required String title,
  required String body,
  PosterData? cover,
}) {
  final reduced = MxMotion.reduced(context);
  return showGeneralDialog<FinishChoice>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Close',
    barrierColor: MxFixed.celebrationBackdrop,
    transitionDuration: reduced ? Duration.zero : MxMotion.fade,
    pageBuilder: (ctx, _, _) => FinishOverlay(
      title: title,
      body: body,
      cover: cover,
      onChoice: (c) => Navigator.of(ctx).pop(c),
    ),
    transitionBuilder: (_, a, _, child) =>
        FadeTransition(opacity: a, child: child),
  );
}

class FinishOverlay extends StatelessWidget {
  const FinishOverlay({
    super.key,
    required this.title,
    required this.body,
    required this.onChoice,
    this.cover,
  });

  final String title;
  final String body;

  /// The book just finished, shown over the words.
  final PosterData? cover;

  /// Null = Not now.
  final ValueChanged<FinishChoice?> onChoice;

  @override
  Widget build(BuildContext context) {
    Widget outline(String label, FinishChoice? choice) => ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 52),
      child: SizedBox(
        width: double.infinity,
        child: MxPressable(
          onPressed: () => onChoice(choice),
          border: const BorderSide(color: MxFixed.artOutline, width: 2),
          overlay: MxFixed.textOnArt.withValues(alpha: 0.08),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
            child: Center(
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: MxText.buttonM.copyWith(color: MxFixed.textOnArt),
              ),
            ),
          ),
        ),
      ),
    );

    return Material(
      type: MaterialType.transparency,
      child: Stack(
        fit: StackFit.expand,
        children: [
          IgnorePointer(
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 6, sigmaY: 6),
              child: const SizedBox.expand(),
            ),
          ),
          const IgnorePointer(child: Confetti(shower: true)),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 32,
                  vertical: 16,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (cover case final cover?) ...[
                      PosterCard(data: cover, width: 140),
                      const SizedBox(height: 26),
                    ],
                    Semantics(
                      header: true,
                      child: Text(
                        title,
                        textAlign: TextAlign.center,
                        style: MxText.display.copyWith(
                          color: MxFixed.textOnArt,
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      body,
                      textAlign: TextAlign.center,
                      style: MxText.bodyL.copyWith(
                        color: MxFixed.celebrationBody,
                      ),
                    ),
                    const SizedBox(height: 22),
                    PrimaryButton(
                      label: 'Take the final test',
                      onPressed: () => onChoice(FinishChoice.finalTest),
                    ),
                    const SizedBox(height: 8),
                    outline('Read again', FinishChoice.readAgain),
                    const SizedBox(height: 8),
                    outline('Your journey', FinishChoice.journey),
                    const SizedBox(height: 8),
                    outline('Not now', null),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
