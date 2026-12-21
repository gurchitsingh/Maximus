// A synthetic catalogue for onboarding: the bundled dev catalogue has a
// single topic.
import 'dart:convert';
import 'dart:io';

import '../app_harness.dart';

const _topics = <(String, String, String, String)>[
  // id, name, era, region
  ('ancient-greece', 'Ancient Greece', 'ancient', 'europe'),
  ('roman-history', 'Roman history', 'ancient', 'europe'),
  ('ancient-india', 'Ancient India', 'ancient', 'asia'),
  ('mongol-empire', 'Mongol Empire', 'medieval', 'asia'),
  ('renaissance', 'Renaissance', 'early-modern', 'europe'),
  ('napoleon', 'Napoleon', 'modern', 'europe'),
  ('ww2', 'WW2', 'modern', 'global'),
];

/// The dev catalogue with [_topics] as its titles (same fields as a real
/// served title, cloned from the first dev topic).
class TopicsSource extends SyncDevSource {
  @override
  Future<String> catalogueJson() {
    final j = jsonDecode(
      File('assets/dev/catalogue.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    final base = Map<String, dynamic>.from((j['titles'] as List).first as Map);
    j['titles'] = [
      for (final (i, t) in _topics.indexed)
        {
          ...base,
          'id': t.$1,
          'name': t.$2,
          'poster_lines': [t.$2.toUpperCase()],
          'era': t.$3,
          'region': t.$4,
          'hero_image_id': null,
          'linked_title_ids': <String>[],
          'rank': i + 1,
        },
    ];
    return Future.value(jsonEncode(j));
  }
}
