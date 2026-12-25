// The picked leaders on Home. Hidden until there is something true to show.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/router.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/widgets.dart';
import '../../data/records/record_store.dart';
import '../../data/repositories/story_repository.dart';
import '../shared/picked_leaders.dart';
import 'leader_widgets.dart';

class LeadersRow extends ConsumerWidget {
  const LeadersRow({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final index = ref.watch(leadersIndexProvider).value;
    final records = ref.watch(recordsProvider(RecordKind.chapter)).value;
    final picked = ref.watch(pickedLeaderIdsProvider);
    if (index == null || records == null) return const SizedBox.shrink();
    final leaders = [for (final id in picked) ?index.leader(id)];
    if (leaders.isEmpty) return const SizedBox.shrink();
    return Enter(
      order: 2,
      child: Padding(
        padding: const EdgeInsets.only(top: MxSpace.sectionGap),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SectionHeader(
              title: 'Learn from a leader',
              trailing: MxTextButton(
                label: 'See all',
                style: MxTextButtonStyle.plain,
                onPressed: () => context.push(AppRoute.leaders.path),
              ),
            ),
            const SizedBox(height: 4),
            PickedLeaderRow(leaders: leaders, records: records),
          ],
        ),
      ),
    );
  }
}
