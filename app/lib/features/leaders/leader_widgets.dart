// Pieces the leader pages share: the portrait cover, the row of picked
// leaders and the progress records behind it.
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/router.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../../core/widgets/widgets.dart';
import '../../data/models/leader.dart';
import '../../data/records/record_store.dart';
import '../shared/story_image.dart';

/// The ids of this leader's finished chapters.
Set<String> doneChapters(List<StoredRecord> records, String leaderId) => {
  for (final r in records)
    if (r.key.startsWith('$leaderId.')) r.key.substring(leaderId.length + 1),
};

void openLeader(BuildContext context, String id) =>
    context.push(AppRoute.leader.location({'leaderId': id}));

/// A leader's portrait with the name across its foot, 2:3.
class LeaderPortrait extends StatelessWidget {
  const LeaderPortrait({
    super.key,
    required this.leader,
    required this.width,
    this.nameSize = 15,
  });

  final LeaderSummary leader;
  final double width;
  final double nameSize;

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    height: width * 1.5,
    decoration: const BoxDecoration(boxShadow: MxElevation.l1),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(MxRadius.poster(width)),
      child: Stack(
        fit: StackFit.expand,
        children: [
          StoryImage('leader:${leader.id}'),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: const [0.4, 1],
                colors: [MxFixed.scrimA(0), MxFixed.scrimA(0.8)],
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
              maxLines: 4,
              textScaler: TextScaler.noScaling,
              style: MxText.cardTitle.copyWith(
                fontSize: nameSize,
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

/// The picked leaders side by side, each with how far the person is.
class PickedLeaderRow extends StatelessWidget {
  const PickedLeaderRow({
    super.key,
    required this.leaders,
    required this.records,
  });

  final List<LeaderSummary> leaders;
  final List<StoredRecord> records;

  static const _width = 137.0;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    padding: const EdgeInsets.fromLTRB(20, 2, 20, 6),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 14,
      children: [for (final l in leaders) _tile(context, l)],
    ),
  );

  Widget _tile(BuildContext context, LeaderSummary l) {
    final c = context.mx;
    final total = l.chapterCount;
    final done = doneChapters(records, l.id).length.clamp(0, total);
    final status = !l.ready
        ? 'Coming soon'
        : done == 0
        ? 'Not started'
        : '$done of $total';
    final muted = MxText.caption.copyWith(color: c.textMuted);
    final body = SizedBox(
      width: _width,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LeaderPortrait(leader: l, width: _width),
          const SizedBox(height: 10),
          if (l.ready && done > 0)
            Row(
              spacing: 8,
              children: [
                Expanded(
                  child: MxProgressBar(value: done / total, fill: c.success),
                ),
                Text(status, style: muted),
              ],
            )
          else
            Text(status, style: muted),
        ],
      ),
    );
    final label = '${l.name}, $status';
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
      borderRadius: BorderRadius.circular(MxRadius.poster(_width)),
      semanticLabel: label,
      child: body,
    );
  }
}
