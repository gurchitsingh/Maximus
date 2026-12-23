import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:maximus/core/widgets/poster_art.dart';

const _fallbackKey = ValueKey('poster-fallback');

Widget _host(Widget child, {Brightness brightness = Brightness.light}) =>
    MaterialApp(
      theme: ThemeData(brightness: brightness),
      home: Scaffold(
        body: Center(child: SizedBox(width: 200, child: child)),
      ),
    );

String _asset(WidgetTester tester) =>
    (tester.widget<Image>(find.byType(Image)).image as AssetImage).assetName;

void main() {
  late PosterManifest manifest;
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    manifest = PosterManifest.parse(
      await rootBundle.loadString(PosterManifest.assetPath),
    );
  });

  test('manifest covers the 26 painted posters', () {
    expect(manifest.entries.length, 26);
    expect(manifest['roman-history']!.lines, ['ROMAN', 'HISTORY']);
    expect(manifest['sikh-history'], isNotNull);
  });

  for (final b in Brightness.values) {
    final time = b == Brightness.dark ? 'evening' : 'day';
    testWidgets('$b shows the $time painting', (tester) async {
      await tester.pumpWidget(
        _host(
          BundledPosterArt(titleId: 'vikings', manifest: manifest),
          brightness: b,
        ),
      );
      await tester.pump();
      expect(_asset(tester), 'assets/posters/vikings.$time.webp');
    });
  }

  for (final crop in PosterCrop.values) {
    testWidgets('crop ${crop.name} has its aspect and offsets the artboard', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          BundledPosterArt(
            titleId: 'french-revolution',
            crop: crop,
            manifest: manifest,
          ),
        ),
      );
      await tester.pump();
      final box = tester.getSize(find.byType(BundledPosterArt));
      expect(box.width / box.height, closeTo(crop.width / crop.height, 1e-6));
      final pos = tester.widget<Positioned>(
        find.ancestor(
          of: find.byType(Image),
          matching: find.byType(Positioned),
        ),
      );
      final scale = box.width / crop.width;
      final window = crop.windowFor('french-revolution');
      expect(pos.left, closeTo(-window.left * scale, 1e-6));
      expect(pos.top, closeTo(-window.top * scale, 1e-6));
      expect(pos.width, closeTo(200 * scale, 1e-6));
    });
  }

  testWidgets('loads the manifest from the asset bundle when none is given', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(const BundledPosterArt(titleId: 'ancient-greece')),
    );
    await tester.runAsync(() => PosterManifest.load(rootBundle));
    await tester.pump();
    await tester.pump();
    expect(_asset(tester), 'assets/posters/ancient-greece.day.webp');
  });

  testWidgets('title with no poster draws the fallback from caller colours', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        BundledPosterArt(
          titleId: 'dotcom-bubble',
          manifest: manifest,
          fallbackBg: const Color(0xFF112233),
          fallbackTint: const Color(0xFFAA5500),
        ),
      ),
    );
    await tester.pump();
    expect(find.byType(Image), findsNothing);
    final deco = tester.widget<DecoratedBox>(find.byKey(_fallbackKey));
    final g = (deco.decoration as BoxDecoration).gradient! as LinearGradient;
    expect(g.colors.last, const Color(0xFF112233));
  });

  testWidgets('manifest entry whose file is missing falls back to its bg', (
    tester,
  ) async {
    final m = PosterManifest({
      'ghost': const PosterEntry(
        bg: Color(0xFF445566),
        tint: Color(0xFFCCBB99),
      ),
    });
    await tester.pumpWidget(
      _host(BundledPosterArt(titleId: 'ghost', manifest: m)),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(_fallbackKey), findsOneWidget);
    final deco = tester.widget<DecoratedBox>(find.byKey(_fallbackKey));
    final g = (deco.decoration as BoxDecoration).gradient! as LinearGradient;
    expect(g.colors.last, const Color(0xFF445566));
  });
}
