import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maximus/data/db/app_database.dart';
import 'package:maximus/data/models/leader.dart';
import 'package:maximus/data/providers.dart';
import 'package:maximus/data/records/record_store.dart';
import 'package:maximus/data/repositories/story_repository.dart';

import '../fakes/fake_story_source.dart';

void main() {
  late AppDatabase db;
  setUp(() => db = AppDatabase(NativeDatabase.memory()));
  tearDown(() => db.close());

  test('leaders, one leader and Meanwhile parse', () async {
    final repo = StoryRepository(db, FakeStorySource());
    final index = await repo.leaders();
    expect(index.leaders, hasLength(12));
    expect(index.leader('napoleon')!.ready, isTrue);
    expect(index.leader('guru-gobind-singh-ji')!.voice, 'max');
    expect(index.problems, isNotEmpty);
    expect(index.pairs.first.rows, hasLength(3));

    final napoleon = await repo.leader('napoleon');
    expect([for (final c in napoleon.chapters) c.id], [
      'who',
      'rise',
      'keep',
      'overcome',
      'yours',
    ]);
    final choice = napoleon.chapters[2].cards.first;
    expect(choice.type, LeaderCardType.choice);
    expect(choice.options[choice.did!], 'Give it up on purpose');

    expect([for (final y in await repo.meanwhile()) y.year], contains(1799));
  });

  test('offline uses the saved copy, and without one it fails', () async {
    await expectLater(
      StoryRepository(db, const NoStorySource()).leaders(),
      throwsStateError,
    );
    await StoryRepository(db, FakeStorySource()).leaders();
    final offline = await StoryRepository(db, const NoStorySource()).leaders();
    expect(offline.leaders, hasLength(12));
  });

  test('records can be added, replaced and removed', () async {
    final container = ProviderContainer(
      overrides: [databaseProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);
    final store = container.read(recordStoreProvider);
    await store.put(RecordKind.chapter, 'napoleon.who');
    await store.put(RecordKind.habit, 'napoleon.yours-1', {'status': 'new'});
    await store.put(RecordKind.habit, 'napoleon.yours-1', {'status': 'worked'});
    final habits = await store.watch(RecordKind.habit).first;
    expect(habits.single.key, 'napoleon.yours-1');
    expect(habits.single.data, {'status': 'worked'});
    await store.remove(RecordKind.habit, 'napoleon.yours-1');
    expect(await store.watch(RecordKind.habit).first, isEmpty);
    expect(await store.watch(RecordKind.chapter).first, hasLength(1));
  });
}
