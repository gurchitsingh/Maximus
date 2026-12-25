// The real leader and Meanwhile data, read from backend/data the way the
// server builds it. Override storySourceProvider with it.
import 'dart:convert';
import 'dart:io';

import 'package:maximus/data/repositories/story_repository.dart';

class FakeStorySource implements StorySource {
  FakeStorySource({this.shortNapoleon = false});

  /// Napoleon as test/fakes/napoleon_short.json: seven cards that stay the
  /// same while the real chapters are edited.
  final bool shortNapoleon;

  static Map<String, dynamic> _read(String path) =>
      jsonDecode(File('../backend/data/$path').readAsStringSync())
          as Map<String, dynamic>;

  Map<String, dynamic>? _leader(String id) =>
      id == 'napoleon' && shortNapoleon
      ? jsonDecode(File('test/fakes/napoleon_short.json').readAsStringSync())
            as Map<String, dynamic>
      : File('../backend/data/leaders/$id.json').existsSync()
      ? _read('leaders/$id.json')
      : null;

  @override
  Future<String> storyJson(String path) async {
    if (path == 'meanwhile') return jsonEncode(_read('meanwhile.json'));
    final names = (_read('leaders/_index.json')['leaders'] as List)
        .cast<Map<String, dynamic>>();
    if (path == 'leaders') {
      return jsonEncode({
        'leaders': [
          for (final l in names)
            {
              ...l,
              'ready': _leader(l['id'] as String) != null,
              'hook': _leader(l['id'] as String)?['hook'] ?? '',
              'chapter_count':
                  (_leader(l['id'] as String)?['chapters'] as List?)?.length ??
                  0,
            },
        ],
        ..._read('leaders/_problems.json'),
        ..._read('leaders/_pairs.json'),
      });
    }
    final id = path.split('/').last;
    final full = _leader(id);
    if (full == null) throw StateError('no leader $id');
    return jsonEncode({...names.firstWhere((l) => l['id'] == id), ...full});
  }
}
