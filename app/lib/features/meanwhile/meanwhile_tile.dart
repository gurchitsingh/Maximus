// The way into Meanwhile from Explore.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/router.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../../core/widgets/widgets.dart';
import '../../data/repositories/story_repository.dart';
import '../shared/story_image.dart';
import 'meanwhile_words.dart';

class MeanwhileTile extends ConsumerWidget {
  const MeanwhileTile({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final years = ref.watch(meanwhileProvider).value;
    if (years == null || years.isEmpty) return const SizedBox.shrink();
    final year = years[featuredIndex(years)];
    // Topic covers are not pictures of the year: only portraits and scenes.
    final pictured = year.places
        .where((p) => !p.image.startsWith('topic:'))
        .take(2)
        .toList();
    final two = pictured.isNotEmpty ? pictured : year.places.take(2).toList();
    final ink = pictured.isEmpty ? context.mx.text : MxFixed.textOnArt;
    final line =
        '${yearLabel(year.year)}, in ${two.map((p) => p.place).join(' and ')}';
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
      child: MxPressable(
        borderRadius: BorderRadius.circular(MxRadius.emptyArt),
        fill: context.mx.surface,
        semanticLabel: 'Meanwhile in the world. $line',
        onPressed: () => context.push(AppRoute.meanwhile.path),
        child: ExcludeSemantics(
          child: Stack(
            children: [
              if (pictured.isNotEmpty) ...[
                Positioned.fill(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final p in pictured)
                        Expanded(child: StoryImage(p.image)),
                    ],
                  ),
                ),
                const Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        stops: [0.3, 1],
                        colors: [Colors.transparent, Color(0xD6000000)],
                      ),
                    ),
                  ),
                ),
              ],
              // Grows past 200 when large text needs it.
              ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: pictured.isEmpty ? 0 : 200,
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.end,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Meanwhile in the world',
                        style: MxText.otdTitle.copyWith(color: ink),
                      ),
                      const SizedBox(height: 6),
                      Text(line, style: MxText.hint.copyWith(color: ink)),
                    ],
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
