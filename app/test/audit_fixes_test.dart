// APP_AUDIT fixes: gold contrast on light surfaces, buttons that grow at 200%
// text scale, the Back button target, the feed loading and error states, and
// image decode sizes.
import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:maximus/core/theme/app_theme.dart';
import 'package:maximus/core/theme/tokens.dart';
import 'package:maximus/core/util/decode_size.dart';
import 'package:maximus/core/widgets/widgets.dart';
import 'package:maximus/data/api/api_error.dart';
import 'package:maximus/data/models/catalogue.dart';
import 'package:maximus/data/providers.dart';
import 'package:maximus/data/repositories/feed_repository.dart';
import 'package:maximus/features/feed/feed_providers.dart';
import 'package:maximus/features/feed/feed_skeleton.dart';

import 'app_harness.dart';
import 'helpers.dart';

double _lum(Color c) {
  double f(double v) =>
      v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * f(c.r) + 0.7152 * f(c.g) + 0.0722 * f(c.b);
}

double contrast(Color a, Color b) {
  final x = _lum(a), y = _lum(b);
  return (math.max(x, y) + 0.05) / (math.min(x, y) + 0.05);
}

/// A 360 dp wide phone, so long labels have to wrap at large text scales.
void useNarrowPhone(WidgetTester tester) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 800);
  addTearDown(tester.view.reset);
}

/// [child] at [scale] text scale, inside a scroll view so a grown button
/// never overflows the test surface.
Widget scaled(Widget child, double scale) => ProviderScope(
  child: MaterialApp(
    theme: MxTheme.build(MxThemeVariant.light),
    home: MediaQuery(
      data: MediaQueryData(
        size: const Size(360, 800),
        textScaler: TextScaler.linear(scale),
      ),
      child: Scaffold(
        body: SingleChildScrollView(
          child: Padding(padding: const EdgeInsets.all(20), child: child),
        ),
      ),
    ),
  ),
);

void main() {
  group('1. accentOnLight contrast', () {
    for (final v in [MxThemeVariant.light, MxThemeVariant.sepia]) {
      test('${v.name}: 3:1 on bg, surface and surfaceRaised', () {
        final c = MxColors.of(v);
        for (final bg in [c.bg, c.surface, c.surfaceRaised]) {
          expect(contrast(c.accentOnLight, bg), greaterThanOrEqualTo(3.0));
        }
      });
      test('${v.name}: accentText stays 4.5:1 on bg', () {
        final c = MxColors.of(v);
        expect(contrast(c.accentText, c.bg), greaterThanOrEqualTo(4.5));
      });
    }

    test('filled buttons keep onAccent text at 4.5:1 on accent', () {
      for (final v in MxThemeVariant.values) {
        final c = MxColors.of(v);
        expect(contrast(c.onAccent, c.accent), greaterThanOrEqualTo(4.5));
      }
    });

    testWidgets('selected segment border, progress fill and step dots use it', (
      tester,
    ) async {
      await tester.pumpWidget(
        themed(
          Column(
            children: [
              SegmentedChoice<int>(
                options: const [1, 2],
                value: 1,
                onChanged: (_) {},
                labelOf: (i) => 'Option $i',
              ),
              const MxProgressBar(value: 0.5),
              const StepBar(current: 1),
            ],
          ),
          variant: MxThemeVariant.light,
        ),
      );
      final c = MxColors.light;
      final shapes = tester
          .widgetList<Material>(
            find.descendant(
              of: find.byType(SegmentedChoice<int>),
              matching: find.byType(Material),
            ),
          )
          .map((m) => (m.shape as ShapeBorder) as OutlinedBorder)
          .map((s) => s.side.color)
          .toList();
      expect(shapes.first, c.accentOnLight);
      expect(shapes.last, c.divider);

      final fills = tester
          .widgetList<DecoratedBox>(
            find.descendant(
              of: find.byType(MxProgressBar),
              matching: find.byType(DecoratedBox),
            ),
          )
          .map((d) => (d.decoration as BoxDecoration).color);
      expect(fills, contains(c.accentOnLight));
      final dots = tester
          .widgetList<Container>(
            find.descendant(
              of: find.byType(StepBar),
              matching: find.byType(Container),
            ),
          )
          .map((d) => (d.decoration as BoxDecoration).color);
      expect(dots.first, c.accentOnLight);
      expect(dots.last, c.surfaceRaised);
    });
  });

  group('2. buttons grow with the text', () {
    const long = 'Continue to the next lesson of this topic';
    final builders = <String, Widget Function()>{
      'PrimaryButton': () => PrimaryButton(label: long, onPressed: () {}),
      'SecondaryButton': () => SecondaryButton(label: long, onPressed: () {}),
      'AccentOutlineButton': () =>
          AccentOutlineButton(label: long, onPressed: () {}),
      'TintButton': () =>
          TintButton(label: long, tint: Colors.teal, onPressed: () {}),
      'MxTextButton': () => MxTextButton(label: long, onPressed: () {}),
    };
    for (final e in builders.entries) {
      testWidgets('${e.key} at 200%: label fits, height above the minimum', (
        tester,
      ) async {
        useNarrowPhone(tester);
        await tester.pumpWidget(scaled(e.value(), 2.0));
        expect(tester.takeException(), isNull);
        final button = tester.getSize(find.byType(MxPressable));
        final text = tester.getSize(find.text(long));
        expect(text.height, lessThanOrEqualTo(button.height));
        // More than one line at 200% means the button actually grew.
        expect(button.height, greaterThan(56));
      });
    }

    testWidgets('PrimaryButton at 100% keeps its 56 dp height', (tester) async {
      useNarrowPhone(tester);
      await tester.pumpWidget(
        scaled(PrimaryButton(label: 'Start', onPressed: () {}), 1.0),
      );
      expect(tester.getSize(find.byType(MxPressable)).height, 56);
    });

    testWidgets('AddButton and PillCta grow at 200%', (tester) async {
      useNarrowPhone(tester);
      await tester.pumpWidget(
        scaled(
          Column(
            children: [
              AddButton(added: false, onPressed: () {}),
              PillCta(
                label: 'Resume this long titled lesson',
                onPressed: () {},
              ),
            ],
          ),
          2.0,
        ),
      );
      expect(tester.takeException(), isNull);
      final heights = tester
          .widgetList<MxPressable>(find.byType(MxPressable))
          .map((p) => tester.getSize(find.byWidget(p)).height);
      expect(heights.every((h) => h >= 40), isTrue);
    });

    testWidgets('SegmentedChoice segments stay equal height at 200%', (
      tester,
    ) async {
      useNarrowPhone(tester);
      await tester.pumpWidget(
        scaled(
          SegmentedChoice<int>(
            options: const [1, 2, 3],
            value: 1,
            onChanged: (_) {},
            labelOf: (i) => ['Light', 'Sepia and warm', 'Dark'][i - 1],
          ),
          2.0,
        ),
      );
      expect(tester.takeException(), isNull);
      final hs = tester
          .widgetList<MxPressable>(find.byType(MxPressable))
          .map((p) => tester.getSize(find.byWidget(p)).height)
          .toSet();
      expect(hs, hasLength(1));
    });
  });

  group('3. Back button', () {
    testWidgets('48 dp target with a "Back" screen-reader label', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      var backs = 0;
      await tester.pumpWidget(
        themed(MxPushedTopBar(title: 'Roman history', onBack: () => backs++)),
      );
      final back = find.bySemanticsLabel('Back');
      expect(back, findsOneWidget);
      final size = tester.getSize(back);
      expect(size.width, greaterThanOrEqualTo(MxSpace.minTouch));
      expect(size.height, greaterThanOrEqualTo(MxSpace.minTouch));
      final data = tester.getSemantics(back);
      expect(data.flagsCollection.isButton, isTrue);
      await tester.tap(back);
      expect(backs, 1);
      handle.dispose();
    });

    testWidgets('keeps the 48 dp target at 200% text scale', (tester) async {
      useNarrowPhone(tester);
      await tester.pumpWidget(
        scaled(const MxPushedTopBar(title: 'A long screen title'), 2.0),
      );
      final size = tester.getSize(find.byType(MxIconButton));
      expect(size, const Size(MxSpace.minTouch, MxSpace.minTouch));
    });
  });

  group('4. feed loading and error states', () {
    testWidgets('FeedSkeleton is announced and animates', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        themed(const SizedBox.expand(child: FeedSkeleton())),
      );
      expect(find.bySemanticsLabel('Loading your feed'), findsOneWidget);
      expect(find.byType(Skeleton), findsWidgets);
      handle.dispose();
    });

    testWidgets('a failed first load shows an error and Try again recovers', (
      tester,
    ) async {
      usePixel8(tester);
      var fail = true;
      await AppHarness.pump(
        tester,
        overrides: [
          feedRepositoryProvider.overrideWith(
            (ref) => _FlakyFeedRepo(ref, () => fail),
          ),
        ],
      );
      await tester.tap(find.text('Feed'));
      await AppHarness.settle(tester);
      expect(find.text('Could not load the feed'), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);

      fail = false;
      await tester.tap(find.text('Try again'));
      await AppHarness.settle(tester);
      expect(find.text('Could not load the feed'), findsNothing);
      expect(find.byType(PageView), findsOneWidget);
    });

    testWidgets('an empty try pool is fetched again on the next change', (
      tester,
    ) async {
      usePixel8(tester);
      late _TryCountingRepo repo;
      final h = await AppHarness.pump(
        tester,
        overrides: [
          feedRepositoryProvider.overrideWith(
            (ref) => repo = _TryCountingRepo(ref),
          ),
        ],
      );
      await tester.tap(find.text('Feed'));
      await AppHarness.settle(tester);
      expect(repo.calls, 1);
      expect(find.textContaining('SAMPLE:'), findsNothing);

      // A study-list change rebuilds the pool; the offline miss is retried.
      repo.offline = false;
      await AppHarness.run(
        tester,
        () => h.db.userStateDao.addToStudyList('roman-history'),
      );
      await AppHarness.settle(tester);
      expect(repo.calls, 2);
      expect(find.textContaining('SAMPLE:').hitTestable(), findsOneWidget);
    });

    testWidgets('an offline failure says so', (tester) async {
      usePixel8(tester);
      await AppHarness.pump(
        tester,
        overrides: [
          feedRepositoryProvider.overrideWith(
            (ref) => _FlakyFeedRepo(
              ref,
              () => true,
              error: const ApiException(code: ApiException.offline),
            ),
          ),
        ],
      );
      await tester.tap(find.text('Feed'));
      await AppHarness.settle(tester);
      expect(find.textContaining('You are offline'), findsOneWidget);
    });
  });

  group('5. image decode size', () {
    test('landscape box decodes by width, in device pixels', () {
      final s = DecodeSize.of(BoxConstraints.tight(const Size(400, 200)), 3);
      expect((s.width, s.height), (1200, null));
    });
    test('portrait box decodes by height', () {
      final s = DecodeSize.of(BoxConstraints.tight(const Size(128, 192)), 2);
      expect((s.width, s.height), (null, 384));
    });
    test('unbounded box decodes at full size', () {
      final s = DecodeSize.of(const BoxConstraints(), 2);
      expect((s.width, s.height), (null, null));
    });
    test('width only when height is unbounded', () {
      final s = DecodeSize.of(const BoxConstraints(maxWidth: 300), 2);
      expect((s.width, s.height), (600, null));
    });

    testWidgets('TitleArt passes the displayed size to the image', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        themed(
          const SizedBox(
            width: 300,
            height: 150,
            child: TitleArt(
              data: ArtData(
                bg: Colors.black,
                tint: Colors.amber,
                imageUrl: 'https://example.org/a.jpg',
              ),
            ),
          ),
        ),
      );
      final img = tester.widget<CachedNetworkImage>(
        find.byType(CachedNetworkImage),
      );
      expect(img.memCacheWidth, 600);
      expect(img.memCacheHeight, isNull);
    });

    testWidgets('PosterArt passes the displayed size to the image', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        themed(
          const SizedBox(
            width: 128,
            height: 192,
            child: PosterArt(
              data: PosterData(
                lines: ['ROMAN', 'HISTORY'],
                lettering: MxLettering.roman,
                bg: Colors.black,
                tint: Colors.amber,
                imageUrl: 'https://example.org/a.jpg',
              ),
            ),
          ),
        ),
      );
      final img = tester.widget<CachedNetworkImage>(
        find.byType(CachedNetworkImage),
      );
      expect(img.memCacheHeight, 384);
      expect(img.memCacheWidth, isNull);
    });
  });
}

/// Builds the real repository but throws from [ownEntries] while [fail].
class _FlakyFeedRepo extends FeedRepository {
  _FlakyFeedRepo(Ref ref, this.fail, {this.error})
    : super(
        ref.watch(contentRepositoryProvider),
        ref.watch(feedSourceProvider),
      );

  final bool Function() fail;
  final Object? error;

  @override
  Future<List<FeedEntry>> ownEntries(
    Catalogue catalogue,
    Iterable<String> studyIds,
  ) {
    if (fail()) return Future.error(error ?? StateError('boom'));
    return super.ownEntries(catalogue, studyIds);
  }
}

/// The real repository whose try pool is empty (as after a failed fetch)
/// while [offline].
class _TryCountingRepo extends FeedRepository {
  _TryCountingRepo(Ref ref)
    : super(
        ref.watch(contentRepositoryProvider),
        ref.watch(feedSourceProvider),
      );

  bool offline = true;
  int calls = 0;

  @override
  Future<List<FeedEntry>> tryEntries(
    Catalogue catalogue,
    List<String> titleIds, {
    int limit = 10,
  }) {
    calls++;
    if (offline) return Future.value(const []);
    return super.tryEntries(catalogue, titleIds, limit: limit);
  }
}
