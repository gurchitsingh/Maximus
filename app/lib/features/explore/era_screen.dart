// One topic group ("Ancient and medieval") as a full page: a fan of its
// covers, then every topic in it.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../../core/widgets/widgets.dart';
import '../../data/providers.dart';
import '../shared/catalogue_states.dart';
import '../shared/title_visuals.dart';
import 'explore_screen.dart' show TitleRow;

class EraScreen extends ConsumerWidget {
  const EraScreen({super.key, required this.groupKey});

  final String groupKey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.mx;
    final catalogue = ref.watch(catalogueProvider);
    final cat = catalogue.value;
    final group = cat?.group(groupKey);
    final titles = [
      for (final t in cat?.titles ?? const [])
        if (t.group == groupKey) t,
    ];
    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            MxPushedTopBar(title: group?.label ?? 'Topics'),
            Expanded(
              child: cat == null
                  ? catalogue.hasError
                        ? CatalogueErrorState(error: catalogue.error)
                        : const PosterRowSkeleton()
                  : titles.isEmpty
                  ? Center(
                      child: EmptyState(
                        title: 'Nothing here yet',
                        body: 'Topics land here once they are written.',
                        actionLabel: 'Go back',
                        onAction: () => Navigator.of(context).maybePop(),
                      ),
                    )
                  : ListView(
                      padding: EdgeInsets.only(
                        bottom: MediaQuery.paddingOf(context).bottom + 24,
                      ),
                      children: [
                        ExcludeSemantics(
                          child: SizedBox(
                            height: 236,
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                if (titles.length > 1)
                                  Transform.translate(
                                    offset: const Offset(-76, 14),
                                    child: Transform.rotate(
                                      angle: -0.16,
                                      child: PosterCard(
                                        data: posterData(titles[1], cat),
                                        width: 116,
                                      ),
                                    ),
                                  ),
                                if (titles.length > 2)
                                  Transform.translate(
                                    offset: const Offset(76, 14),
                                    child: Transform.rotate(
                                      angle: 0.16,
                                      child: PosterCard(
                                        data: posterData(titles[2], cat),
                                        width: 116,
                                      ),
                                    ),
                                  ),
                                PosterCard(
                                  data: posterData(titles.first, cat),
                                  width: 130,
                                ),
                              ],
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
                          child: Text(
                            titles.length == 1
                                ? '1 topic'
                                : '${titles.length} topics',
                            style: MxText.body.copyWith(color: c.textMuted),
                          ),
                        ),
                        for (final t in titles)
                          TitleRow(
                            title: t,
                            catalogue: cat,
                            onTap: (id) => openTitleSheet(context, id),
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
