// Home "Your quiz scores" (DESIGN_SPEC 7.15, CONTRACTS 7.1) for the two most
// recently attempted titles. A v1 title shows its best score, a v2 title the
// best rating band of its final test (LESSON_FORMAT 4.4).
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/widgets/widgets.dart';
import '../../data/db/app_database.dart' show QuizResultRow;
import '../../data/providers.dart';
import 'quiz_providers.dart';
import 'title_quizzes.dart';

typedef QuizTile = ({String score, String topic, bool sets});

/// The Home tiles, at most two. A v2 title has none until its final test is
/// done, and a title has none while its lesson format is still loading.
final quizTilesProvider = Provider<List<QuizTile>>((ref) {
  final catalogue = ref.watch(catalogueProvider).value;
  final results =
      ref.watch(quizResultsProvider).value ?? const <QuizResultRow>[];
  final tiles = <QuizTile>[];
  for (final s in ref.watch(quizBestScoresProvider)) {
    final t = catalogue?.title(s.titleId);
    if (t == null) continue;
    final detail = ref.watch(titleDetailProvider(s.titleId));
    final d = detail.value;
    if (d == null && !detail.hasError) continue;
    if (d != null && d.hasQuizSets) {
      final best = d.bestAttempts(results)[finalQuizKey];
      if (best == null) continue;
      tiles.add((
        score: bestLine(finalQuizKey, best, sets: true),
        topic: t.name,
        sets: true,
      ));
    } else {
      // v1, or a title that cannot load right now.
      tiles.add((score: '${s.score}/${s.total}', topic: t.name, sets: false));
    }
    if (tiles.length == 2) break;
  }
  return tiles;
});

class QuizScores extends ConsumerWidget {
  const QuizScores({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tiles = ref.watch(quizTilesProvider);
    if (tiles.isEmpty) return const EmptyScores();

    Widget tile(int i) => i < tiles.length
        ? ScoreTile(
            score: tiles[i].score,
            topic: tiles[i].topic,
            compact: tiles[i].sets,
          )
        : const SizedBox.shrink();

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: tile(0)),
          const SizedBox(width: 10),
          Expanded(child: tile(1)),
        ],
      ),
    );
  }
}
