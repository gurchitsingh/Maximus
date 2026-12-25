// "Today" on Home: an idea that is back, and the open weekly test. Hidden
// when there is neither (docs/LEADERS_CONTRACT.md 5).
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/router.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/widgets.dart';
import '../../domain/weekly/days.dart';
import '../recall/recall_providers.dart';
import 'slim_row.dart';
import 'weekly_providers.dart';

class TodaySection extends ConsumerWidget {
  const TodaySection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final idea = ref.watch(dueIdeaProvider).value;
    final test = ref.watch(weeklyTestProvider).value;
    final monday = dayKey(ref.watch(openWeekProvider));
    final score = ref.watch(weeklyScoreProvider(monday));
    final open = test != null && score.hasValue && score.value == null;
    if (idea == null && !open) return const SizedBox.shrink();

    final run = ref.watch(weeklyRunProvider);
    final started = run != null && dayKey(run.test.monday) == monday;
    return Enter(
      child: Padding(
        padding: const EdgeInsets.only(top: 34),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SectionHeader(title: 'Today'),
            const SizedBox(height: MxSpace.headingToContent),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: MxSpace.gutter),
              child: Column(
                spacing: 12,
                children: [
                  if (idea != null)
                    SlimRow(
                      icon: MxIcons.spark,
                      title: 'One idea is back',
                      body: 'See if it stuck',
                      onTap: () => context.push(AppRoute.recall.path),
                    ),
                  if (open)
                    SlimRow(
                      icon: MxIcons.trophy,
                      title: 'Weekly test',
                      body: started
                          ? 'Go on from question ${run.index + 1}'
                          : '${test.questions.length} questions on what you read',
                      onTap: () => context.push(AppRoute.weeklyTest.path),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
