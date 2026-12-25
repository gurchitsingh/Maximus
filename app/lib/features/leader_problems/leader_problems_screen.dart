// "What is on your mind?" (docs/LEADERS_CONTRACT.md, picture 9).
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/router.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../../core/widgets/widgets.dart';
import '../../data/models/leader.dart';
import 'parts.dart';

/// The matches that can be opened: the leader has a story to read.
List<(LeaderSummary, ProblemMatch)> readyMatches(
  LeadersIndex index,
  LeaderProblem problem,
) => [
  for (final m in problem.matches)
    if (index.leader(m.leaderId) case final l? when l.ready) (l, m),
];

class LeaderProblemsScreen extends StatelessWidget {
  const LeaderProblemsScreen({super.key});

  @override
  Widget build(BuildContext context) => LeaderPage(
    title: 'Start from my problem',
    child: WithLeaders(
      builder: (context, index) {
        final problems = [
          for (final p in index.problems)
            if (readyMatches(index, p).isNotEmpty) p,
        ];
        if (problems.isEmpty) {
          return const EmptyState(
            title: 'Nothing here yet',
            body: 'The leaders’ stories are still being written.',
          );
        }
        final c = context.mx;
        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 30),
          children: [
            MaxSays(
              MaxPose.search,
              height: 128,
              child: Text(
                'What is on your mind?',
                style: MxText.option.copyWith(color: c.text),
              ),
            ),
            const SizedBox(height: 26),
            for (final (i, p) in problems.indexed)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Enter(
                  order: i,
                  child: TapCard(
                    onPressed: () => context.push(
                      AppRoute.leaderMatch.location({'problemId': p.id}),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            p.text,
                            style: MxText.rowTitleL.copyWith(color: c.text),
                          ),
                        ),
                        const SizedBox(width: 12),
                        MxIcon(
                          MxIcons.chevronRight,
                          size: 18,
                          color: c.textMuted,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    ),
  );
}
