// "Your week in 15 questions": what was read since Monday, and the way in.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../../core/widgets/widgets.dart';
import '../../data/providers.dart';
import '../shared/story_image.dart';
import '../shared/title_visuals.dart';
import 'question_page.dart';
import 'weekly_providers.dart';

class WeeklyStart extends StatelessWidget {
  const WeeklyStart({super.key, required this.test, required this.onStart});

  final WeeklyTest test;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final c = context.mx;
    return Column(
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: RoundButton(
              icon: MxIcons.x,
              label: 'Close',
              onPressed: () => leavePage(context),
            ),
          ),
        ),
        Expanded(
          child: LayoutBuilder(
            builder: (_, box) => SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: box.maxHeight),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _Fan(test.parts),
                    const SizedBox(height: 24),
                    Semantics(
                      header: true,
                      child: Text(
                        'Your week in ${test.questions.length} questions',
                        textAlign: TextAlign.center,
                        style: MxText.display.copyWith(
                          fontSize: 32,
                          height: 1.12,
                          color: c.text,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Only what you read since Monday.',
                      textAlign: TextAlign.center,
                      style: MxText.bodyL.copyWith(color: c.textMuted),
                    ),
                    const SizedBox(height: 26),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: c.surface,
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: Column(
                        children: [for (final p in test.parts) _PartRow(p)],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
          child: PrimaryButton(label: 'Start the test', onPressed: onStart),
        ),
      ],
    );
  }
}

class _PartRow extends StatelessWidget {
  const _PartRow(this.part);

  final WeekPart part;

  @override
  Widget build(BuildContext context) {
    final c = context.mx;
    return MergeSemantics(
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 50),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            children: [
              Expanded(
                flex: 3,
                child: Text(
                  part.name,
                  style: MxText.rowTitle.copyWith(
                    fontWeight: FontWeight.w600,
                    color: c.text,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: Text(
                  part.amount,
                  textAlign: TextAlign.right,
                  style: MxText.hint.copyWith(
                    fontWeight: FontWeight.w400,
                    color: c.textMuted,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Up to three covers held like a hand of cards, a leader in front when
/// there is one. Decoration: the list under it says what they are.
class _Fan extends ConsumerWidget {
  const _Fan(this.parts);

  final List<WeekPart> parts;

  static const _width = 122.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final catalogue = ref.watch(catalogueProvider).value;
    Widget? cover(WeekPart p) {
      if (p.leaderId case final id?) return _LeaderCover(id, p.name);
      final t = p.title;
      return t == null || catalogue == null
          ? null
          : PosterCard(data: posterData(t, catalogue), width: _width);
    }

    final covers = [
      for (final p in [
        ...parts.where((p) => p.leaderId != null),
        ...parts.where((p) => p.leaderId == null),
      ])
        ?cover(p),
    ].take(3).toList();
    // Front, left, right.
    final places = covers.length == 2
        ? const [(Offset(30, 0), 0.07), (Offset(-36, 8), -0.13)]
        : const [
            (Offset.zero, 0.0),
            (Offset(-62, 14), -0.18),
            (Offset(62, 14), 0.18),
          ];
    return ExcludeSemantics(
      child: SizedBox(
        height: 226,
        child: Stack(
          alignment: Alignment.center,
          children: [
            for (var i = covers.length - 1; i >= 0; i--)
              Transform.translate(
                offset: places[i].$1,
                child: Transform.rotate(
                  angle: places[i].$2,
                  child: PopIn(order: i == 0 ? 2 : i - 1, child: covers[i]),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// A leader's portrait in the same box as a topic's cover.
class _LeaderCover extends StatelessWidget {
  const _LeaderCover(this.id, this.name);

  final String id;
  final String name;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(MxRadius.poster(_Fan._width)),
    child: SizedBox(
      width: _Fan._width,
      height: _Fan._width * 1.5,
      child: Stack(
        fit: StackFit.expand,
        children: [
          StoryImage('leader:$id'),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment(0, -0.2),
                end: Alignment.bottomCenter,
                colors: [Color(0x00000000), Color(0xB8000000)],
              ),
            ),
          ),
          Positioned(
            left: 8,
            right: 8,
            bottom: 11,
            child: Text(
              name,
              textAlign: TextAlign.center,
              textScaler: TextScaler.noScaling,
              style: MxText.hint.copyWith(
                fontWeight: FontWeight.w800,
                height: 1.12,
                color: MxFixed.textOnArt,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
