// Leaders and Meanwhile (docs/LEADERS_CONTRACT.md): JSON documents from /v1,
// with the last good copy kept in `cached_docs` for offline use.
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../db/app_database.dart';
import '../models/leader.dart';
import '../models/meanwhile.dart';
import '../providers.dart';

abstract interface class StorySource {
  /// GET /v1/[path]: `leaders`, `leaders/<id>` or `meanwhile`.
  Future<String> storyJson(String path);
}

/// No bundled copy: without the API (widget tests, the dev build) every
/// story provider ends in an error and its section hides. Tests override
/// this with test/fakes/fake_story_source.dart.
class NoStorySource implements StorySource {
  const NoStorySource();

  @override
  Future<String> storyJson(String path) =>
      Future.error(StateError('no story source for $path'));
}

final storySourceProvider = Provider<StorySource>(
  (_) => const NoStorySource(),
);

class StoryRepository {
  StoryRepository(this.db, this.source);

  final AppDatabase db;
  final StorySource source;

  Future<LeadersIndex> leaders() => _load('leaders', LeadersIndex.fromJson);

  Future<Leader> leader(String id) => _load('leaders/$id', Leader.fromJson);

  Future<List<MeanwhileYear>> meanwhile() =>
      _load('meanwhile', MeanwhileYear.listFromJson);

  /// A saved copy is used when the fetch fails or takes over 8 seconds.
  Future<T> _load<T>(
    String path,
    T Function(Map<String, dynamic>) parse,
  ) async {
    final key = 'story:$path';
    final saved = await db.contentCacheDao.doc(key);
    try {
      final fetch = source.storyJson(path);
      final body = await (saved == null
          ? fetch
          : fetch.timeout(const Duration(seconds: 8)));
      final parsed = parse(jsonDecode(body) as Map<String, dynamic>);
      await db.contentCacheDao.putDoc(key, body);
      return parsed;
    } catch (_) {
      if (saved == null) rethrow;
      return parse(jsonDecode(saved.payload) as Map<String, dynamic>);
    }
  }
}

final storyRepositoryProvider = Provider<StoryRepository>(
  (ref) => StoryRepository(
    ref.watch(databaseProvider),
    ref.watch(storySourceProvider),
  ),
);

Duration? _noRetry(int count, Object error) => null;

final leadersIndexProvider = FutureProvider<LeadersIndex>(
  (ref) => ref.watch(storyRepositoryProvider).leaders(),
  retry: _noRetry,
);

final leaderProvider = FutureProvider.family<Leader, String>(
  (ref, id) => ref.watch(storyRepositoryProvider).leader(id),
  retry: _noRetry,
);

final meanwhileProvider = FutureProvider<List<MeanwhileYear>>(
  (ref) => ref.watch(storyRepositoryProvider).meanwhile(),
  retry: _noRetry,
);
