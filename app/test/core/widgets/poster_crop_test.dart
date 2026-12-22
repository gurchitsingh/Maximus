// Wide crops are centred on each poster's subject, so the Library hero and the
// sheet banner show the recognisable part and not empty sky.
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maximus/core/theme/app_theme.dart';
import 'package:maximus/core/theme/tokens.dart';
import 'package:material_ui/material_ui.dart';
import 'package:maximus/core/widgets/widgets.dart';

void main() {
  test('wide crops show the Colosseum, not the sun and clouds', () {
    // The building spans y 160 to 284 of the 200 x 300 artboard.
    final banner = PosterCrop.banner.windowFor('roman-history');
    expect(banner.top, greaterThanOrEqualTo(150));
    final hero = PosterCrop.hero.windowFor('roman-history');
    expect(hero.top, lessThanOrEqualTo(160));
    expect(hero.bottom, greaterThanOrEqualTo(284));
  });

  testWidgets('every bundled poster keeps its crops on the artboard', (
    tester,
  ) async {
    final manifest = (await tester.runAsync(
      () => PosterManifest.load(rootBundle),
    ))!;
    for (final id in manifest.entries.keys) {
      expect(PosterCrop.focusY, contains(id), reason: '$id needs a focus');
      for (final crop in PosterCrop.values) {
        final w = crop.windowFor(id);
        expect(w.size, Size(crop.width, crop.height));
        expect(w.top, inInclusiveRange(0, 300 - crop.height), reason: id);
      }
    }
  });

  testWidgets('the hero art slot is 4:3 at the top of a shorter banner', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: MxTheme.build(MxThemeVariant.values.first),
        home: Scaffold(
          body: ListView(
            children: [
              HeroBanner(
                art: const ArtData(bg: Colors.black, tint: Colors.white),
                lines: const ['ROMAN', 'HISTORY'],
                brief: 'A brief.',
                onTap: () {},
              ),
            ],
          ),
        ),
      ),
    );
    expect(tester.getSize(find.byType(HeroBanner)).height, 380);
    expect(tester.getSize(find.byType(TitleArt)), const Size(400, 300));
  });
}
