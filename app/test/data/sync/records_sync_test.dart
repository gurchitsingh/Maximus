// The five leader record kinds through the sync service (CONTRACTS 15.1,
// LEADERS_CONTRACT 4) against the fake /v1/me/sync.
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maximus/data/api/auth_tokens.dart';
import 'package:maximus/data/db/app_database.dart';
import 'package:maximus/data/records/record_store.dart';
import 'package:maximus/data/sync/sync_api.dart';
import 'package:maximus/data/sync/sync_record.dart';
import 'package:maximus/data/sync/sync_service.dart';

import '../../fakes/fake_auth.dart';

const _samples = <RecordKind, (String, Map<String, dynamic>)>{
  RecordKind.chapter: ('napoleon.who', {}),
  RecordKind.habit: ('napoleon.yours-1', {'status': 'worked', 'note': 'mine'}),
  RecordKind.pairChoice: ('after-you-win', {'leader_id': 'ashoka'}),
  RecordKind.weeklyTest: (
    '2026-12-21',
    {
      'score': 4,
      'total': 5,
      'parts': [
        {'id': 'napoleon', 'right': 4, 'total': 5},
      ],
      'wrong_ids': ['napoleon.q012'],
    },
  ),
  RecordKind.recall: ('napoleon.q012', {'box': 1, 'due': '2026-12-28'}),
};

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late FakeAuthBackend backend;
  late FakeUser ada;
  late DateTime now;

  /// One phone signed in as Ada.
  Future<(AppDatabase, RecordStore, SyncService)> phone() async {
    final store = MemoryTokenStore({
      TokenKeys.refreshToken: backend.issueRefresh(ada.email),
      TokenKeys.userId: ada.id,
    });
    final tokens = AuthTokens(store);
    final db = AppDatabase(NativeDatabase.memory(), clock: () => now);
    final sync = SyncService(
      db: db,
      api: SyncApi(fakeApiClient(backend, tokens)),
      userId: () => store.read(TokenKeys.userId),
    );
    addTearDown(() async {
      sync.dispose();
      tokens.dispose();
      await db.close();
    });
    return (db, DriftRecordStore(db), sync);
  }

  setUp(() {
    backend = FakeAuthBackend();
    ada = backend.addUser('ada@example.com');
    now = DateTime.utc(2026, 12, 25, 10);
  });

  Future<void> fill(RecordStore store) async {
    for (final MapEntry(key: kind, value: (key, data)) in _samples.entries) {
      await store.put(kind, key, data);
    }
  }

  test('all five kinds reach the account and a second phone', () async {
    final (db1, store1, sync1) = await phone();
    await fill(store1);
    expect(await db1.syncDao.dirtyCount(), 5);
    expect(await sync1.flush(), SyncResult.ok);
    expect(await db1.syncDao.dirtyCount(), 0);

    final (db2, store2, sync2) = await phone();
    expect(await sync2.flush(), SyncResult.ok);
    for (final MapEntry(key: kind, value: (key, data)) in _samples.entries) {
      expect(backend.sync.live(ada.id, kind.value).single.data, data);
      final r = (await store2.watch(kind).first).single;
      expect((r.key, r.updatedAt), (key, now), reason: kind.value);
      expect(r.data, data);
    }
    expect(await db2.syncDao.dirtyCount(), 0);
  });

  test('the newer change wins both ways, and a delete travels', () async {
    final (db1, store1, sync1) = await phone();
    final (_, store2, sync2) = await phone();
    const key = 'napoleon.yours-1';
    await store1.put(RecordKind.habit, key, {'status': 'new', 'note': ''});
    await sync1.flush();
    await sync2.flush();

    now = now.add(const Duration(minutes: 1));
    await store1.put(RecordKind.habit, key, {'status': 'not_yet', 'note': ''});
    now = now.add(const Duration(minutes: 1));
    await store2.put(RecordKind.habit, key, {'status': 'worked', 'note': ''});
    await sync2.flush();
    await sync1.flush(); // the older edit is superseded
    expect(
      (await store1.watch(RecordKind.habit).first).single.data['status'],
      'worked',
    );

    now = now.add(const Duration(minutes: 1));
    await store1.remove(RecordKind.habit, key);
    await sync1.flush();
    expect(await db1.select(db1.records).get(), isEmpty);
    await sync2.flush();
    expect(await store2.watch(RecordKind.habit).first, isEmpty);
  });

  test('Clear my data empties the account too, notes at once', () async {
    final (db, store, sync) = await phone();
    await fill(store);
    // A note from a phone whose clock is ahead is cleared as well.
    backend.sync.put(ada.id, SyncKind.habit, 'ashoka.yours-1', {
      'status': 'new',
      'note': 'ahead',
    }, now.add(const Duration(minutes: 4)));
    await sync.flush();
    now = now.add(const Duration(minutes: 1));
    await db.clearMyData();
    final rows = await db.select(db.records).get();
    expect(rows, hasLength(6));
    expect(rows.every((r) => r.deleted && r.dirty && r.data == '{}'), isTrue);
    await sync.flush();
    for (final kind in RecordKind.values) {
      expect(backend.sync.live(ada.id, kind.value), isEmpty);
      expect(await store.watch(kind).first, isEmpty);
    }
    expect(await db.select(db.records).get(), isEmpty);
  });

  test('sign-out wipes this phone and keeps the account', () async {
    final (db, store, sync) = await phone();
    await fill(store);
    await sync.flush();
    await db.wipeUserData();
    expect(await db.select(db.records).get(), isEmpty);
    await sync.flush();
    for (final kind in RecordKind.values) {
      expect(await store.watch(kind).first, hasLength(1));
    }
  });

  test('a record made while the app is open syncs by itself', () async {
    final (db, store, sync) = await phone();
    final quick = SyncService(
      db: db,
      api: sync.api,
      userId: sync.userId,
      debounce: const Duration(milliseconds: 20),
    )..start();
    addTearDown(quick.dispose);
    await quick.syncNow();
    await store.put(RecordKind.chapter, 'napoleon.who');
    for (var i = 0; i < 100 && await db.syncDao.dirtyCount() > 0; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    expect(backend.sync.live(ada.id, SyncKind.chapter), hasLength(1));
  });

  test('a note is never printed, even when saving it fails', () async {
    final lines = <String>[];
    final old = debugPrint;
    debugPrint = (m, {wrapWidth}) => lines.add('$m');
    addTearDown(() => debugPrint = old);

    final (db, _, sync) = await phone();
    await db.customStatement(
      'CREATE TRIGGER no BEFORE INSERT ON records '
      "BEGIN SELECT RAISE(ABORT, 'refused'); END",
    );
    backend.sync.put(ada.id, SyncKind.habit, 'napoleon.yours-1', {
      'status': 'new',
      'note': 'my private worry',
    }, now);
    expect(await sync.flush(), SyncResult.failed);
    expect(lines.join('\n'), contains('sync failed'));
    expect(lines.join('\n'), isNot(contains('my private worry')));
  });
}
