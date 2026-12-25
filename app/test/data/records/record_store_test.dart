// RecordStore on its own table (LEADERS_CONTRACT 4, CONTRACTS 15).
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maximus/data/db/app_database.dart';
import 'package:maximus/data/providers.dart';
import 'package:maximus/data/records/record_store.dart';
import 'package:maximus/data/sync/sync_record.dart';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late AppDatabase db;
  late RecordStore store;
  var now = DateTime.utc(2026, 12, 25, 10);

  setUp(() {
    now = DateTime.utc(2026, 12, 25, 10);
    db = AppDatabase(NativeDatabase.memory(), clock: () => now);
    store = DriftRecordStore(db);
  });
  tearDown(() => db.close());

  test('the record kinds are the sync kinds', () {
    expect({for (final k in RecordKind.values) k.value}, SyncKind.records);
    expect(SyncKind.all, containsAll(SyncKind.records));
  });

  test('the provider writes to the records table, never to settings', () async {
    final container = ProviderContainer(
      overrides: [databaseProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);
    final before = await db.settingsDao.readAll();
    await container.read(recordStoreProvider).put(RecordKind.pairChoice, 'p', {
      'leader_id': 'ashoka',
    });
    expect(await db.settingsDao.readAll(), before);
    final row = (await db.select(db.records).get()).single;
    expect((row.kind, row.key, row.dirty), ('leader_pair', 'p', true));
  });

  test('kinds stay apart, keep their order and carry their time', () async {
    await store.put(RecordKind.chapter, 'napoleon.who');
    await store.put(RecordKind.chapter, 'napoleon.rise');
    await store.put(RecordKind.recall, 'napoleon.q001', {
      'box': 1,
      'due': '2026-12-28',
    });
    await store.put(RecordKind.chapter, 'napoleon.who');
    final chapters = await store.watch(RecordKind.chapter).first;
    expect(chapters.map((r) => r.key), ['napoleon.who', 'napoleon.rise']);
    expect(chapters.last.updatedAt, now);
    expect(chapters.last.updatedAt.isUtc, isTrue);
  });

  test('watch follows changes', () async {
    final seen = <int>[];
    final sub = store
        .watch(RecordKind.chapter)
        .listen((r) => seen.add(r.length));
    addTearDown(sub.cancel);
    await pumpEventQueue();
    await store.put(RecordKind.chapter, 'napoleon.who');
    await pumpEventQueue();
    await store.remove(RecordKind.chapter, 'napoleon.who');
    await pumpEventQueue();
    expect(seen, [0, 1, 0]);
  });

  test('a removed habit is a tombstone without its note, and can come '
      'back', () async {
    const key = 'napoleon.yours-1';
    await store.put(RecordKind.habit, key, {'status': 'new', 'note': 'mine'});
    await store.remove(RecordKind.habit, key);
    await store.remove(RecordKind.habit, 'never.yours-1');
    final row = (await db.select(db.records).get()).single;
    expect((row.deleted, row.dirty, row.data), (true, true, '{}'));
    expect(await store.watch(RecordKind.habit).first, isEmpty);

    await store.put(RecordKind.habit, key, {'status': 'new', 'note': ''});
    final back = (await store.watch(RecordKind.habit).first).single;
    expect(back.updatedAt, now.add(const Duration(milliseconds: 2)));
  });

  test('a note is cut at 500 code points, between whole characters', () async {
    Future<String> stored(String note) async {
      await store.put(RecordKind.habit, 'napoleon.yours-1', {
        'status': 'new',
        'note': note,
      });
      final r = (await store.watch(RecordKind.habit).first).single;
      expect(r.data['status'], 'new');
      return r.data['note'] as String;
    }

    expect(await stored('x' * 500), 'x' * 500);
    expect(await stored('x' * 501), 'x' * 500);
    expect(await stored('🙂' * 500), '🙂' * 500);
    // A family emoji is 5 code points: 499 letters leave no room for one.
    expect(await stored('${'x' * 499}👨‍👩‍👧'), 'x' * 499);
  });
}
