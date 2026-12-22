// Wide crops are centred on each poster's subject, so the topic
// sheet banner show the recognisable part and not empty sky.
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show Size;
import 'package:maximus/core/widgets/widgets.dart';

void main() {
  test('wide crops show the Colosseum, not the sun and clouds', () {
    // The building spans y 85 to 215 of the 200 x 300 artboard.
    final banner = PosterCrop.banner.windowFor('roman-history');
    expect(banner.top, greaterThanOrEqualTo(85));
    final hero = PosterCrop.hero.windowFor('roman-history');
    expect(hero.top, lessThanOrEqualTo(90));
    expect(hero.bottom, greaterThanOrEqualTo(215));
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
}
