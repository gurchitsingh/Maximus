// Validator for app/assets/posters and app/assets/marky. Fails when a picture
// breaks the size rules or the manifest and the files disagree.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:maximus/features/onboarding/onboarding_data.dart';

List<File> _webps(String dir) => Directory(
  dir,
).listSync().whereType<File>().where((f) => f.path.endsWith('.webp')).toList();

String _name(File f) => f.uri.pathSegments.last;

void main() {
  final manifest = jsonDecode(
    File('assets/posters/manifest.json').readAsStringSync(),
  ) as Map<String, dynamic>;

  test('manifest entries are well formed', () {
    expect(manifest, isNotEmpty);
    final hex = RegExp(r'^#[0-9A-Fa-f]{6}$');
    manifest.forEach((id, v) {
      final m = v as Map<String, dynamic>;
      expect(m['bg'], matches(hex), reason: id);
      expect(m['tint'], matches(hex), reason: id);
      expect(m['lettering'], isA<String>(), reason: id);
      final lines = m['lines'] as List<dynamic>;
      expect(lines.length, inInclusiveRange(1, 2), reason: id);
      for (final l in lines) {
        expect((l as String).length, lessThanOrEqualTo(24), reason: id);
      }
    });
  });

  test('every topic has a day and an evening painting, and no strays', () {
    final expected = {
      for (final id in manifest.keys) ...['$id.day.webp', '$id.evening.webp'],
    };
    final actual = _webps('assets/posters').map(_name).toSet();
    expect(expected.difference(actual), isEmpty, reason: 'missing files');
    expect(actual.difference(expected), isEmpty, reason: 'unlisted files');
  });

  test('every leader has a portrait, small, and no strays', () {
    final files = _webps('assets/leaders');
    expect(files.map(_name).toSet(), {
      for (final l in OnboardingLeaders.all) '${l.key}.webp',
    });
    for (final f in files) {
      expect(f.lengthSync(), lessThanOrEqualTo(120 * 1024), reason: _name(f));
    }
  });

  test('paintings stay small', () {
    for (final f in _webps('assets/posters')) {
      expect(f.lengthSync(), lessThanOrEqualTo(90 * 1024), reason: _name(f));
    }
  });

  testWidgets('every painting is 2:3', (tester) async {
    await tester.runAsync(() async {
      for (final f in _webps('assets/posters')) {
        final codec = await ui.instantiateImageCodec(f.readAsBytesSync());
        final image = (await codec.getNextFrame()).image;
        expect(image.width * 3, image.height * 2, reason: _name(f));
        image.dispose();
        codec.dispose();
      }
    });
  });

  test('every Marky pose has a still for reduced motion', () {
    final names = _webps('assets/marky').map(_name).toSet();
    final poses = names.where((n) => !n.contains('-still'));
    expect(poses, isNotEmpty);
    for (final n in poses) {
      expect(names, contains(n.replaceFirst('.webp', '-still.webp')));
    }
  });
}
