// One leader: the portrait, the chapters and the way to ask them.
import 'dart:math' as math;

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
import '../share/source_sheet.dart';
import '../shared/story_image.dart';
import 'leader_widgets.dart';

class LeaderScreen extends ConsumerWidget {
  const LeaderScreen({super.key, required this.leaderId});

  final String leaderId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final leader = ref.watch(leaderProvider(leaderId));
    final records = ref.watch(recordsProvider(RecordKind.chapter)).value;
    final value = leader.value;
    if (value != null && records != null && value.chapters.isNotEmpty) {
      return _Page(value, doneChapters(records, leaderId));
    }
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const MxPushedTopBar(title: 'Leader'),
            Expanded(
              child: leader.isLoading || (value != null && records == null)
                  ? const LoadingState()
                  : leader.hasError
                  ? ErrorState(
                      onRetry: () => ref.invalidate(leaderProvider(leaderId)),
                    )
                  : const EmptyState(
                      title: 'Coming soon',
                      body: 'This story is still being written.',
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Page extends StatelessWidget {
  const _Page(this.leader, this.done);

  final Leader leader;
  final Set<String> done;

  @override
  Widget build(BuildContext context) {
    final chapters = leader.chapters;
    final current = chapters.indexWhere((ch) => !done.contains(ch.id));
    final open = current < 0;
    final ask = leader.voice == 'max'
        ? 'Ask Max about ${leader.name}'
        : 'Ask ${leader.name}';
    void openChapter(LeaderChapter ch) => context.push(
      AppRoute.leaderChapter.location({
        'leaderId': leader.id,
        'chapterId': ch.id,
      }),
    );
    void openChat() =>
        context.push(AppRoute.leaderChat.location({'leaderId': leader.id}));
    final size = MediaQuery.sizeOf(context);
    return Scaffold(
      body: Stack(
        children: [
          Column(
            children: [
              Expanded(
                child: ListView(
                  padding: EdgeInsets.zero,
                  children: [
                    _Hero(leader, height: math.min(430, size.height * 0.48)),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 22, 20, 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        spacing: 10,
                        children: [
                          for (final (i, ch) in chapters.indexed)
                            Enter(
                              order: i,
                              rise: 12,
                              child: _ChapterRow(
                                number: i + 1,
                                name: ch.name,
                                done: done.contains(ch.id),
                                current: i == current,
                                onTap: done.contains(ch.id) || i == current
                                    ? () => openChapter(ch)
                                    : null,
                              ),
                            ),
                          const SizedBox(height: 4),
                          _AskCard(
                            leader: leader,
                            title: ask,
                            open: open,
                            count: chapters.length,
                            onTap: openChat,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                  child: PrimaryButton(
                    label: open ? ask : 'Continue chapter ${current + 1}',
                    onPressed: open
                        ? openChat
                        : () => openChapter(chapters[current]),
                  ),
                ),
              ),
            ],
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  RoundButton(
                    icon: MxIcons.chevronLeft,
                    label: 'Back',
                    fill: MxFixed.feedActionBg,
                    color: MxFixed.textOnArt,
                    onPressed: () => Navigator.of(context).maybePop(),
                  ),
                  RoundButton(
                    icon: MxIcons.info,
                    label: 'Sources',
                    fill: MxFixed.feedActionBg,
                    color: MxFixed.textOnArt,
                    onPressed: () => showSourceSheet(context, leader.sources),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero(this.leader, {required this.height});

  final Leader leader;
  final double height;

  @override
  Widget build(BuildContext context) {
    final c = context.mx;
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: height),
      child: Stack(
        alignment: Alignment.bottomLeft,
        children: [
          Positioned.fill(child: StoryImage('leader:${leader.id}')),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: const [0, 0.26, 0.46, 0.98],
                  colors: [
                    MxFixed.scrimA(0.3),
                    MxFixed.scrimA(0),
                    c.bg.withValues(alpha: 0),
                    c.bg,
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(20, height * 0.55, 20, 6),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    leader.name,
                    style: MxText.display.copyWith(fontSize: 38, color: c.text),
                  ),
                ),
                const SizedBox(height: 6),
                Text(leader.hook, style: MxText.bodyL.copyWith(color: c.text)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ChapterRow extends StatelessWidget {
  const _ChapterRow({
    required this.number,
    required this.name,
    required this.done,
    required this.current,
    required this.onTap,
  });

  final int number;
  final String name;
  final bool done;
  final bool current;

  /// Null for a chapter that is not open yet.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.mx;
    final radius = BorderRadius.circular(MxRadius.resume);
    final side = BorderSide(color: c.accent, width: 2);
    final row = Container(
      constraints: const BoxConstraints(minHeight: 66),
      padding: const EdgeInsets.fromLTRB(12, 10, 16, 10),
      decoration: current
          ? BoxDecoration(
              borderRadius: radius,
              border: Border(
                top: side,
                left: side,
                right: side,
                bottom: side.copyWith(width: 5),
              ),
            )
          : null,
      child: Row(
        spacing: 14,
        children: [
          Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: done
                  ? c.success
                  : current
                  ? c.accent
                  : c.surfaceRaised,
              borderRadius: BorderRadius.circular(13),
            ),
            child: done
                ? const MxIcon(
                    MxIcons.check,
                    size: 18,
                    strokeWidth: 3.2,
                    color: MxFixed.textOnArt,
                  )
                : Text(
                    '$number',
                    style: MxText.rowTitle.copyWith(
                      color: current ? c.onAccent : c.textMuted,
                    ),
                  ),
          ),
          Expanded(
            child: Text(name, style: MxText.rowTitleL.copyWith(color: c.text)),
          ),
        ],
      ),
    );
    final label =
        'Chapter $number, $name${done
            ? ', done'
            : current
            ? ''
            : ', locked'}';
    if (onTap == null) {
      return Semantics(
        container: true,
        label: label,
        excludeSemantics: true,
        child: Opacity(
          opacity: 0.6,
          child: DecoratedBox(
            decoration: BoxDecoration(color: c.surface, borderRadius: radius),
            child: row,
          ),
        ),
      );
    }
    return MxPressable(
      onPressed: onTap,
      fill: c.surface,
      overlay: c.text.withValues(alpha: 0.08),
      borderRadius: radius,
      semanticLabel: label,
      child: row,
    );
  }
}

class _AskCard extends StatelessWidget {
  const _AskCard({
    required this.leader,
    required this.title,
    required this.open,
    required this.count,
    required this.onTap,
  });

  final Leader leader;
  final String title;
  final bool open;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.mx;
    final radius = BorderRadius.circular(24);
    final who = leader.voice == 'max'
        ? 'Max'
        : leader.chapters.first.name.contains(' she ')
        ? 'her'
        : 'him';
    final sub = open
        ? 'Tell $who what is bothering you'
        : 'Opens after chapter $count';
    final row = Container(
      constraints: const BoxConstraints(minHeight: 84),
      padding: const EdgeInsets.fromLTRB(12, 12, 16, 12),
      child: Row(
        spacing: 14,
        children: [
          Opacity(
            opacity: open ? 1 : 0.5,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(MxRadius.tile),
              child: SizedBox.square(
                dimension: 60,
                child: StoryImage('leader:${leader.id}'),
              ),
            ),
          ),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: MxText.rowTitleL.copyWith(color: c.text)),
                const SizedBox(height: 2),
                Text(
                  sub,
                  style: MxText.hint.copyWith(
                    fontWeight: FontWeight.w400,
                    color: c.textMuted,
                  ),
                ),
              ],
            ),
          ),
          if (!open) MxIcon(MxIcons.lock, size: 20, color: c.textMuted),
        ],
      ),
    );
    // Its own key: the bottom button carries the same words once open.
    const key = ValueKey('ask-card');
    if (!open) {
      return Semantics(
        key: key,
        container: true,
        label: '$title, locked. $sub',
        excludeSemantics: true,
        child: DecoratedBox(
          decoration: BoxDecoration(color: c.surface, borderRadius: radius),
          child: row,
        ),
      );
    }
    return MxPressable(
      key: key,
      onPressed: onTap,
      fill: c.surface,
      overlay: c.text.withValues(alpha: 0.08),
      borderRadius: radius,
      child: row,
    );
  }
}
