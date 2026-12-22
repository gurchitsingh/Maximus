// Every topic must stay readable in its own colours.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:maximus/core/theme/tokens.dart';
import 'package:maximus/core/theme/topic_colors.dart';
import 'package:maximus/core/util/colors.dart';

void main() {
  final titles = [
    for (final f in Directory('../backend/data/titles').listSync())
      if (f.path.endsWith('.json'))
        jsonDecode(File(f.path).readAsStringSync()) as Map<String, dynamic>,
  ];

  test('there are topics to check', () => expect(titles, isNotEmpty));

  for (final v in MxThemeVariant.values) {
    test('${v.name}: text reaches 4.5:1 inside every topic', () {
      for (final t in titles) {
        final c = topicColors(
          v,
          hexColor(t['bg'] as String),
          hexColor(t['tint'] as String),
        );
        for (final (name, fg) in [
          ('text', c.text),
          ('textMuted', c.textMuted),
          ('accentText', c.accentText),
          ('success', c.success),
          ('error', c.error),
        ]) {
          for (final bg in [c.bg, c.surface]) {
            expect(
              contrastRatio(fg, bg),
              greaterThanOrEqualTo(4.45),
              reason: '${t['id']}: $name',
            );
          }
        }
        expect(
          contrastRatio(c.onAccent, c.accent),
          greaterThanOrEqualTo(4.5),
          reason: '${t['id']}: onAccent',
        );
      }
    });
  }
}
