// The hub: your leaders, two ways in, and all of them.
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
import '../shared/picked_leaders.dart';
import 'leader_widgets.dart';

class LeadersScreen extends ConsumerWidget {
  const LeadersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final index = ref.watch(leadersIndexProvider);
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            MxPushedTopBar(
              title: 'Learn from a leader',
              trailing: MxIconButton(
                icon: MxIcons.bookmark,
                label: 'My playbook',
                onPressed: () => context.push(AppRoute.playbook.path),
              ),
            ),
            Expanded(
              child: index.when(
                skipLoadingOnRefresh: false,
                loading: () => const LoadingState(),
                error: (_, _) => ErrorState(
                  onRetry: () => ref.invalidate(leadersIndexProvider),
                ),
                data: (i) => i.leaders.isEmpty
                    ? const EmptyState(
                        title: 'No leaders yet',
                        body: 'Their stories are still being written.',
                      )
                    : _Hub(i),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Hub extends ConsumerWidget {
  const _Hub(this.index);

  final LeadersIndex index;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final records =
        ref.watch(recordsProvider(RecordKind.chapter)).value ?? const [];
    final mine = [
      for (final id in ref.watch(pickedLeaderIdsProvider)) ?index.leader(id),
    ];
    final all = [
      ...index.leaders.where((l) => l.ready),
      ...index.leaders.where((l) => !l.ready),
    ];
    final pair = index.pairs.firstOrNull;
    return ListView(
      padding: const EdgeInsets.only(top: 16, bottom: 40),
      children: [
        if (mine.isNotEmpty) ...[
          const SectionHeader(title: 'Your leaders'),
          const SizedBox(height: MxSpace.headingToContent),
          Enter(
            child: PickedLeaderRow(leaders: mine, records: records),
          ),
          const SizedBox(height: 36),
        ],
        Enter(
          order: 1,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: MxSpace.gutter),
            child: Column(
              spacing: 10,
              children: [
                if (index.problems.isNotEmpty)
                  _Way(
                    icon: MxIcons.chat,
                    title: 'Start from my problem',
                    sub: 'Find a leader who faced it too',
                    onTap: () => context.push(AppRoute.leaderProblems.path),
                  ),
                if (pair != null)
                  _Way(
                    icon: MxIcons.spark,
                    title: 'Two leaders, one problem',
                    sub: pair.question,
                    onTap: () => context.push(
                      AppRoute.leaderPair.location({'pairId': pair.id}),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 36),
        const SectionHeader(title: 'All leaders'),
        const SizedBox(height: MxSpace.headingToContent),
        Enter(
          order: 2,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: MxSpace.gutter),
            child: LayoutBuilder(
              builder: (context, box) {
                final w = ((box.maxWidth - 24) / 3).floorToDouble();
                return Wrap(
                  spacing: 12,
                  runSpacing: 18,
                  children: [for (final l in all) _cell(context, l, w)],
                );
              },
            ),
          ),
        ),
      ],
    );
  }

  Widget _cell(BuildContext context, LeaderSummary l, double width) {
    final sub = !l.ready
        ? 'Coming soon'
        : l.chapterCount == 1
        ? '1 chapter'
        : '${l.chapterCount} chapters';
    final portrait = LeaderPortrait(leader: l, width: width, nameSize: 12);
    final body = SizedBox(
      width: width,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          l.ready ? portrait : Opacity(opacity: 0.42, child: portrait),
          const SizedBox(height: 7),
          Text(
            sub,
            style: MxText.caption.copyWith(color: context.mx.textMuted),
          ),
        ],
      ),
    );
    final label = '${l.name}, $sub';
    if (!l.ready) {
      return Semantics(
        container: true,
        label: label,
        excludeSemantics: true,
        child: body,
      );
    }
    return MxPressable(
      onPressed: () => openLeader(context, l.id),
      borderRadius: BorderRadius.circular(MxRadius.poster(width)),
      semanticLabel: label,
      child: body,
    );
  }
}

/// One line you can tap: icon, two lines of text, arrow.
class _Way extends StatelessWidget {
  const _Way({
    required this.icon,
    required this.title,
    required this.sub,
    required this.onTap,
  });

  final MxIcons icon;
  final String title;
  final String sub;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.mx;
    return MxPressable(
      onPressed: onTap,
      fill: c.surface,
      overlay: c.text.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(MxRadius.resume),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 72),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 16, 12),
          child: Row(
            spacing: 14,
            children: [
              Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: c.surfaceRaised,
                  borderRadius: BorderRadius.circular(MxRadius.thumb),
                ),
                child: MxIcon(icon, size: 20, color: c.accentOnLight),
              ),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: MxText.rowTitle.copyWith(color: c.text)),
                    Text(
                      sub,
                      style: MxText.sub.copyWith(
                        fontWeight: FontWeight.w400,
                        color: c.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              MxIcon(MxIcons.chevronRight, size: 18, color: c.textMuted),
            ],
          ),
        ),
      ),
    );
  }
}
