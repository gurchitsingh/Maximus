// Two leaders, one problem (docs/LEADERS_CONTRACT.md, picture 12). The choice
// is the person's own note: no votes, no percentages.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/router.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../../core/widgets/widgets.dart';
import '../../data/models/leader.dart';
import '../../data/records/record_store.dart';
import '../../data/repositories/story_repository.dart';
import '../shared/story_image.dart';
import 'parts.dart';

class LeaderPairScreen extends ConsumerWidget {
  const LeaderPairScreen({super.key, required this.pairId});

  final String pairId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final index = ref.watch(leadersIndexProvider).value;
    final at = index?.pairs.indexWhere((p) => p.id == pairId) ?? -1;
    final pair = at < 0 ? null : index!.pairs[at];
    final a = pair == null ? null : index!.leader(pair.a);
    final b = pair == null ? null : index!.leader(pair.b);
    // The bar is named after the pair once there is one.
    return LeaderPage(
      title: pair?.question ?? 'Two leaders',
      child: WithLeaders(
        builder: (context, index) => pair == null || a == null || b == null
            ? const EmptyState(
                title: 'Nothing here yet',
                body: 'This pair is not available.',
              )
            : _Pair(
                key: ValueKey(pair.id),
                pair: pair,
                a: a,
                b: b,
                next: at + 1 < index.pairs.length ? index.pairs[at + 1] : null,
              ),
      ),
    );
  }
}

class _Pair extends ConsumerWidget {
  const _Pair({
    super.key,
    required this.pair,
    required this.a,
    required this.b,
    required this.next,
  });

  final LeaderPair pair;
  final LeaderSummary a;
  final LeaderSummary b;
  final LeaderPair? next;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.mx;
    final chosen = ref
        .watch(recordsProvider(RecordKind.pairChoice))
        .value
        ?.where((r) => r.key == pair.id)
        .firstOrNull
        ?.data['leader_id'];
    Widget vote(LeaderSummary l) => Expanded(
      child: ChoicePill(
        label: l.name,
        chosen: chosen == l.id,
        toggled: chosen == l.id,
        onPressed: () => ref.read(recordStoreProvider).put(
          RecordKind.pairChoice,
          pair.id,
          {'leader_id': l.id},
        ),
      ),
    );
    TextStyle cell() => MxText.rowTitle.copyWith(color: c.text, height: 1.4);
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 22, 20, 0),
          sliver: SliverList.list(
            children: [
              Row(
                children: [
                  Expanded(child: _Portrait(a)),
                  const SizedBox(width: 14),
                  Expanded(child: _Portrait(b)),
                ],
              ),
              for (final row in pair.rows) ...[
                const SizedBox(height: 22),
                MergeSemantics(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        row.label,
                        style: MxText.sub.copyWith(color: c.textMuted),
                      ),
                      const SizedBox(height: 7),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              row.a,
                              semanticsLabel: '${a.name}: ${row.a}',
                              style: cell(),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Text(
                              row.b,
                              semanticsLabel: '${b.name}: ${row.b}',
                              style: cell(),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        SliverFillRemaining(
          hasScrollBody: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 28, 20, 24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Semantics(
                  liveRegion: true,
                  child: Text(
                    chosen == null
                        ? 'Whose way would you take?'
                        : 'Saved in your playbook',
                    textAlign: TextAlign.center,
                    style: MxText.segment.copyWith(color: c.text),
                  ),
                ),
                const SizedBox(height: 12),
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [vote(a), const SizedBox(width: 12), vote(b)],
                  ),
                ),
                if (next case final n?) ...[
                  const SizedBox(height: 8),
                  MxTextButton(
                    label: 'Next pair',
                    onPressed: () => context.pushReplacement(
                      AppRoute.leaderPair.location({'pairId': n.id}),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _Portrait extends StatelessWidget {
  const _Portrait(this.leader);

  final LeaderSummary leader;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(MxRadius.poster(168)),
    child: AspectRatio(
      aspectRatio: 168 / 214,
      child: Stack(
        fit: StackFit.expand,
        children: [
          StoryImage('leader:${leader.id}'),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: const Alignment(0, -0.2),
                end: Alignment.bottomCenter,
                colors: [Colors.transparent, MxFixed.scrimA(0.8)],
              ),
            ),
          ),
          Positioned(
            left: 8,
            right: 8,
            bottom: 11,
            child: Text(
              leader.name,
              textAlign: TextAlign.center,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: MxText.option.copyWith(color: MxFixed.textOnArt),
            ),
          ),
        ],
      ),
    ),
  );
}
