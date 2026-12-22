// The idea card: the lesson's name on the front, its one idea on the back.
// Tap to turn it over. With reduce motion on it changes sides at once.
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../../core/widgets/widgets.dart';
import '../../data/providers.dart';
import '../shared/title_visuals.dart';
import 'ideas.dart';

class IdeaCard extends StatelessWidget {
  const IdeaCard({
    super.key,
    required this.idea,
    required this.turned,
    required this.onTurn,
  });

  final Idea idea;

  /// True shows the back.
  final bool turned;
  final VoidCallback onTurn;

  @override
  Widget build(BuildContext context) {
    final still = MxMotion.reduced(context);
    return Semantics(
      container: true,
      button: true,
      label: turned
          ? '${idea.lesson.heading}. ${idea.text}'
          : 'Idea card, ${idea.lesson.heading}',
      hint: turned ? 'Turns back to the front' : 'Turns the card over',
      onTap: onTurn,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTurn,
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: turned ? 1 : 0),
          duration: still ? Duration.zero : const Duration(milliseconds: 520),
          curve: Curves.easeInOutCubic,
          builder: (context, t, _) {
            final back = t > 0.5;
            final angle = t * math.pi;
            return Transform(
              alignment: Alignment.center,
              transform: Matrix4.identity()
                ..setEntry(3, 2, 0.0011)
                ..rotateY(back ? angle - math.pi : angle),
              child: _Face(child: back ? _Back(idea) : _Front(idea)),
            );
          },
        ),
      ),
    );
  }
}

class _Face extends StatelessWidget {
  const _Face({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = context.mx;
    return Container(
      width: double.infinity,
      height: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(32),
        border: Border.all(color: c.accent, width: 4),
      ),
      child: child,
    );
  }
}

class _Front extends ConsumerWidget {
  const _Front(this.idea);
  final Idea idea;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.mx;
    final cat = ref.watch(catalogueProvider).value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(MxRadius.poster(64)),
          child: SizedBox(
            width: 64,
            height: 96,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (cat == null)
                  ColoredBox(color: c.surfaceRaised)
                else
                  PosterArt(data: posterData(idea.title, cat)),
                const BookSpine(),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        // Shrinks before it clips, on a short phone with large text.
        Expanded(
          child: LayoutBuilder(
            builder: (_, box) => FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: box.maxWidth,
                child: Text(
                  idea.lesson.heading,
                  style: MxText.onboardTitle.copyWith(color: c.text),
                ),
              ),
            ),
          ),
        ),
        Center(
          child: Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: c.accentContainer,
            ),
            child: Container(
              width: 16,
              height: 16,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: c.accent,
              ),
            ),
          ),
        ),
        const SizedBox(height: 20),
        Text(
          idea.title.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: MxText.rowTitle.copyWith(color: c.accentText),
        ),
        const SizedBox(height: 2),
        Text(
          'Lesson ${idea.lesson.index} of ${idea.lessonCount}',
          style: MxText.sub.copyWith(
            fontWeight: FontWeight.w400,
            color: c.textMuted,
          ),
        ),
      ],
    );
  }
}

class _Back extends StatelessWidget {
  const _Back(this.idea);
  final Idea idea;

  @override
  Widget build(BuildContext context) {
    final c = context.mx;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          idea.lesson.heading,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: MxText.rowTitle.copyWith(color: c.text),
        ),
        const SizedBox(height: 14),
        Divider(color: c.divider, height: 1),
        Expanded(
          child: LayoutBuilder(
            builder: (_, box) => Align(
              alignment: Alignment.centerLeft,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: SizedBox(
                  width: box.maxWidth,
                  child: Text(
                    idea.text,
                    style: MxText.cardTitle.copyWith(
                      height: 1.4,
                      color: c.accentText,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// The bookmark that keeps an idea at the top of the Library.
class SaveIdeaButton extends ConsumerWidget {
  const SaveIdeaButton({super.key, required this.idea});

  final Idea idea;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.mx;
    final saved = ref.watch(savedIdeaIdsProvider).contains(idea.lesson.id);
    return RoundButton(
      icon: MxIcons.bookmark,
      label: 'Save this idea',
      diameter: 56,
      toggled: saved,
      fill: saved ? c.accent : c.surfaceRaised,
      color: saved ? c.onAccent : c.text,
      onPressed: () => ref
          .read(databaseProvider)
          .userStateDao
          .toggleFactSaved(factId: idea.lesson.id, titleId: idea.title.id),
    );
  }
}

/// One idea from the collection, opened over the Library.
class IdeaSheet extends StatefulWidget {
  const IdeaSheet({super.key, required this.idea, required this.onRead});

  final Idea idea;

  /// "Read the lesson".
  final VoidCallback onRead;

  @override
  State<IdeaSheet> createState() => _IdeaSheetState();
}

class _IdeaSheetState extends State<IdeaSheet> {
  // Already collected: open on the idea itself.
  bool _turned = true;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SizedBox(
        height: (MediaQuery.sizeOf(context).height * 0.5).clamp(300, 440),
        child: IdeaCard(
          idea: widget.idea,
          turned: _turned,
          onTurn: () => setState(() => _turned = !_turned),
        ),
      ),
      const SizedBox(height: 16),
      Row(
        spacing: 10,
        children: [
          Expanded(
            child: SecondaryButton(
              label: 'Read the lesson',
              onPressed: () {
                Navigator.of(context).pop();
                widget.onRead();
              },
            ),
          ),
          SaveIdeaButton(idea: widget.idea),
        ],
      ),
    ],
  );
}
