// My topics: every book you have opened, one at a time or as a shelf.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/router.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../../core/widgets/widgets.dart';
import '../../data/db/app_database.dart';
import '../../data/models/catalogue.dart';
import '../../data/models/title.dart';
import '../../data/providers.dart';
import '../journey/journey_screen.dart' show openJourney;
import '../shared/catalogue_states.dart';
import '../shared/title_visuals.dart';

enum _Show { all, finished, reading }

class MyTopicsScreen extends ConsumerStatefulWidget {
  const MyTopicsScreen({super.key});

  @override
  ConsumerState<MyTopicsScreen> createState() => _MyTopicsScreenState();
}

class _MyTopicsScreenState extends ConsumerState<MyTopicsScreen> {
  var _show = _Show.all;
  bool _shelf = false;

  @override
  Widget build(BuildContext context) {
    final c = context.mx;
    final catalogue = ref.watch(catalogueProvider);
    final cat = catalogue.value;
    final opened = {
      for (final r
          in ref.watch(progressProvider).value ?? const <LessonProgressRow>[])
        r.titleId,
    };
    final all = [
      for (final id in opened)
        if (cat?.title(id) case final t?) t,
    ];
    final finished = [
      for (final t in all)
        if (ref.watch(titleProgressProvider(t.id)).finished) t,
    ];
    final reading = [
      for (final t in all)
        if (!finished.contains(t)) t,
    ];
    final shown = switch (_show) {
      _Show.all => all,
      _Show.finished => finished,
      _Show.reading => reading,
    };

    final Widget body;
    if (cat == null) {
      body = catalogue.hasError
          ? CatalogueErrorState(error: catalogue.error)
          : const PosterRowSkeleton();
    } else if (all.isEmpty) {
      body = Center(
        child: SingleChildScrollView(
          child: EmptyState(
            title: 'No topics yet',
            body: 'Open a topic and its book lands here.',
            actionLabel: 'Browse topics',
            onAction: () => context.go(AppRoute.explore.path),
          ),
        ),
      );
    } else if (shown.isEmpty) {
      body = Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Text(
            _show == _Show.finished
                ? 'Nothing finished yet. Read every lesson of a topic and it '
                      'moves here.'
                : 'Everything you opened is finished.',
            textAlign: TextAlign.center,
            style: MxText.bodyL.copyWith(color: c.textMuted),
          ),
        ),
      );
    } else {
      body = _shelf
          ? _Shelf(titles: shown, catalogue: cat)
          : _Carousel(
              key: ValueKey(_show),
              titles: shown,
              catalogue: cat,
            );
    }

    Widget chip(_Show s, String label) {
      final on = s == _show;
      return Padding(
        padding: const EdgeInsets.only(right: 8),
        child: MxPressable(
          onPressed: () => setState(() => _show = s),
          selected: on,
          fill: on ? c.accent : c.surface,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 17),
            child: Text(
              label,
              style: MxText.chip.copyWith(color: on ? c.onAccent : c.text),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            MxPushedTopBar(
              title: 'My topics',
              trailing: RoundButton(
                icon: _shelf ? MxIcons.book : MxIcons.library,
                label: _shelf ? 'One at a time' : 'Show as a shelf',
                onPressed: () => setState(() => _shelf = !_shelf),
              ),
            ),
            if (all.isNotEmpty)
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(20, 4, 12, 12),
                child: Row(
                  children: [
                    chip(_Show.all, 'All ${all.length}'),
                    chip(_Show.finished, 'Finished ${finished.length}'),
                    chip(_Show.reading, 'In progress ${reading.length}'),
                  ],
                ),
              ),
            Expanded(child: body),
          ],
        ),
      ),
    );
  }
}

class _Carousel extends StatefulWidget {
  const _Carousel({super.key, required this.titles, required this.catalogue});

  final List<TitleSummary> titles;
  final Catalogue catalogue;

  @override
  State<_Carousel> createState() => _CarouselState();
}

class _CarouselState extends State<_Carousel> {
  final _page = PageController(viewportFraction: 0.72);
  int _i = 0;

  @override
  void dispose() {
    _page.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final i = _i.clamp(0, widget.titles.length - 1);
    return Column(
      children: [
        Expanded(
          child: PageView.builder(
            controller: _page,
            itemCount: widget.titles.length,
            onPageChanged: (i) => setState(() => _i = i),
            itemBuilder: (context, n) => AnimatedScale(
              scale: n == i ? 1 : 0.88,
              duration: MxMotion.reduced(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 220),
              child: Center(
                child: LayoutBuilder(
                  builder: (_, box) => PosterCard(
                    data: posterData(widget.titles[n], widget.catalogue),
                    // As big as the space allows: covers are 2 wide, 3 high.
                    width: (box.maxHeight / 1.5).clamp(90, 236).toDouble(),
                    onTap: () => openTitleSheet(context, widget.titles[n].id),
                  ),
                ),
              ),
            ),
          ),
        ),
        _Details(title: widget.titles[i]),
        SizedBox(height: MediaQuery.paddingOf(context).bottom + 24),
      ],
    );
  }
}

class _Details extends ConsumerWidget {
  const _Details({required this.title});

  final TitleSummary title;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.mx;
    final p = ref.watch(titleProgressProvider(title.id));
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
      child: Column(
        children: [
          SizedBox(
            width: 210,
            child: MxProgressBar(value: p.fraction, fill: c.success),
          ),
          const SizedBox(height: 18),
          Text(
            title.name,
            textAlign: TextAlign.center,
            style: MxText.cardTitle.copyWith(color: c.text),
          ),
          const SizedBox(height: 6),
          Text(
            '${p.completed} of ${lessonCount(title)}',
            style: MxText.body.copyWith(color: c.textMuted),
          ),
          const SizedBox(height: 18),
          SizedBox(
            width: 210,
            child: PrimaryButton(
              label: p.finished ? 'Your journey' : 'Continue',
              onPressed: () => openJourney(context, title.id),
            ),
          ),
        ],
      ),
    );
  }
}

class _Shelf extends StatelessWidget {
  const _Shelf({required this.titles, required this.catalogue});

  final List<TitleSummary> titles;
  final Catalogue catalogue;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final w = (box.maxWidth - 40 - 24) / 3;
      return SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          4,
          20,
          MediaQuery.paddingOf(context).bottom + 24,
        ),
        child: Wrap(
          spacing: 12,
          runSpacing: 16,
          children: [
            for (final t in titles)
              PosterCard(
                data: posterData(t, catalogue),
                width: w,
                onTap: () => openTitleSheet(context, t.id),
              ),
          ],
        ),
      );
    },
  );
}
