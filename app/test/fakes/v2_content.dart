// A v2 copy of the roman-history sample (docs/LESSON_FORMAT.md 2.2): every
// lesson gets 2 pages. Lesson 1 page 1 has a context block and an image
// whose file exists; its page 2 has a key block and an image brief whose
// file is not made yet. Other titles are served unchanged.
import 'dart:convert';
import 'dart:io';

import '../app_harness.dart';

const v2P1Para1 = 'Rome began as a few farming villages on seven hills.';
const v2P1Para2 = 'Its people traded along the river Tiber.';
const v2Context =
    'Romans later told that twins raised by a wolf founded the city. '
    'The story gave the young town a proud past.';
const v2P2Para = 'In 509 BCE the Romans drove out their last king.';
const v2Key = 'Rome became a republic ruled by elected officials.';

Map<String, dynamic> v2RomanHistory() {
  final j = jsonDecode(
    File('assets/dev/roman-history.json').readAsStringSync(),
  ) as Map<String, dynamic>;
  j['lesson_format'] = 2;
  for (final l in (j['lessons'] as List).cast<Map<String, dynamic>>()) {
    final first = l['index'] == 1;
    l['pages'] = [
      {
        'n': 1,
        'role': 'before_and_cause',
        'body': first
            ? '$v2P1Para1\n\n$v2P1Para2'
            : 'Page one of ${l['heading']}.',
        'blocks': [
          if (first)
            {
              'type': 'context',
              'text': v2Context,
              'source_ids': ['roman-history.s01'],
            },
        ],
        'names': <Object>[],
        'image': first
            ? {
                'id': 'roman-history.i02',
                'scene_brief': 'Shepherds on a green hill above a river',
              }
            : null,
        'source_ids': ['roman-history.s01'],
      },
      {
        'n': 2,
        'role': 'event_and_result',
        'body': first ? v2P2Para : 'Page two of ${l['heading']}.',
        'blocks': [
          {
            'type': 'key',
            'text': first ? v2Key : 'Key fact of ${l['heading']}.',
            'source_ids': ['roman-history.s01'],
          },
        ],
        'names': <Object>[],
        // A brief whose puppet image is not made yet.
        'image': first
            ? {
                'id': 'roman-history.i99',
                'scene_brief': 'Citizens vote in a square of the new republic',
              }
            : null,
        'source_ids': ['roman-history.s01'],
      },
    ];
  }
  return j;
}

class V2DevSource extends SyncDevSource {
  @override
  Future<String> titleJson(String id) => id == 'roman-history'
      ? Future.value(jsonEncode(v2RomanHistory()))
      : super.titleJson(id);
}
