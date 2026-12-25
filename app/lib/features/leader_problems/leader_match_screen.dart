// The leaders who faced one problem (docs/LEADERS_CONTRACT.md, picture 10).
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/router.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../../core/widgets/widgets.dart';
import '../shared/story_image.dart';
import 'leader_problems_screen.dart';
import 'parts.dart';

class LeaderMatchScreen extends StatelessWidget {
  const LeaderMatchScreen({super.key, required this.problemId});

  final String problemId;

  @override
  Widget build(BuildContext context) => LeaderPage(
    title: 'Start from my problem',
    child: WithLeaders(
      builder: (context, index) {
        final problem = index.problems
            .where((p) => p.id == problemId)
            .firstOrNull;
        final matches = problem == null
            ? const <Never>[]
            : readyMatches(index, problem);
        if (problem == null || matches.isEmpty) {
          return const EmptyState(
            title: 'Nothing here yet',
            body: 'No leader’s story covers this one yet.',
          );
        }
        final c = context.mx;
        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 30),
          children: [
            Semantics(
              header: true,
              child: Text(
                problem.text,
                style: MxText.onboardTitle.copyWith(color: c.text),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'They faced it too.',
              style: MxText.bodyL.copyWith(color: c.textMuted),
            ),
            const SizedBox(height: 24),
            for (final (i, (leader, match)) in matches.indexed)
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Enter(
                  order: i,
                  child: TapCard(
                    padding: const EdgeInsets.all(12),
                    onPressed: () => context.push(
                      AppRoute.leader.location({'leaderId': leader.id}),
                    ),
                    child: Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(
                            MxRadius.poster(88),
                          ),
                          child: SizedBox(
                            width: 88,
                            height: 132,
                            child: StoryImage('leader:${leader.id}'),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                leader.name,
                                style: MxText.option.copyWith(color: c.text),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                match.line,
                                style: MxText.body.copyWith(color: c.text),
                              ),
                            ],
                          ),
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
