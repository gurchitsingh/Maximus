// Picks made before there was an account (CONTRACTS 15.5): a new account
// receives them, an account that has its own picks keeps those.
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maximus/data/api/auth_tokens.dart';
import 'package:maximus/data/db/app_database.dart';
import 'package:maximus/data/sync/sync_api.dart';
import 'package:maximus/data/sync/sync_dao.dart';
import 'package:maximus/data/sync/sync_record.dart';
import 'package:maximus/data/sync/sync_service.dart';

import '../../fakes/fake_auth.dart';
import '../../fakes/fake_sync.dart';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late FakeAuthBackend backend;
  late FakeSyncServer server;
  late FakeUser ada;
  late AuthTokens tokens;
  late AppDatabase db;
  late SyncService sync;
  Map<String, String>? pulled;

  final now = DateTime.utc(2026, 12, 21, 10);
  final before = DateTime.utc(2026, 12, 1);

  setUp(() async {
    backend = FakeAuthBackend();
    server = backend.sync;
    ada = backend.addUser('ada@example.com');
    final store = MemoryTokenStore({
      TokenKeys.refreshToken: backend.issueRefresh(ada.email),
      TokenKeys.userId: ada.id,
    });
    tokens = AuthTokens(store);
    db = AppDatabase(NativeDatabase.memory(), clock: () => now);
    pulled = null;
    sync = SyncService(
      db: db,
      api: SyncApi(fakeApiClient(backend, tokens)),
      userId: () => store.read(TokenKeys.userId),
      onSettingsPulled: (s) => pulled = s,
    );
    // Onboarding on the device, with no account.
    await db.settingsDao.write(SettingKeys.theme, 'light');
    await db.userStateDao.setInterests('topic_pick', ['ww2', 'napoleon']);
    await db.userStateDao.setInterests('leader_pick', ['napoleon']);
    await db.userStateDao.addToStudyList('ww2');
    await db.settingsDao.write(SettingKeys.onboardingDone, 'true');
  });

  tearDown(() async {
    sync.dispose();
    tokens.dispose();
    await db.close();
  });

  void accountPick(String title) =>
      server.put(ada.id, SyncKind.interest, 'topic_pick:$title', {
        'kind': 'topic_pick',
        'title_id': title,
        'position': 0,
        'picked_at': zTime(before),
      }, before);

  Set<String> onServer() => {
    for (final r in server.live(ada.id, SyncKind.interest)) r.id,
  };

  Future<Set<String>> onDevice() async => {
    for (final r in await db.userStateDao.watchInterests().first)
      '${r.kind}:${r.titleId}',
  };

  test('a new account receives everything picked on the device', () async {
    expect(await sync.flush(), SyncResult.ok);
    const picks = {
      'topic_pick:ww2',
      'topic_pick:napoleon',
      'leader_pick:napoleon',
    };
    expect(onServer(), picks);
    expect(await onDevice(), picks);
    String? setting(String k) =>
        server.record(ada.id, SyncKind.setting, k)?.data?['value'] as String?;
    expect(setting('theme'), 'light');
    expect(setting('onboarding_done'), 'true');
    expect(server.live(ada.id, SyncKind.studyItem).single.id, 'ww2');
  });

  test("an account's own picks replace newer local ones", () async {
    accountPick('roman-history');
    server.put(ada.id, SyncKind.setting, 'theme', {'value': 'dark'}, before);

    expect(await sync.flush(), SyncResult.ok);
    expect(onServer(), {'topic_pick:roman-history'});
    expect(await onDevice(), {'topic_pick:roman-history'});
    expect(
      server.record(ada.id, SyncKind.setting, 'theme')!.data!['value'],
      'dark',
    );
    expect(await db.settingsDao.read(SettingKeys.theme), 'dark');
    expect(pulled?['theme'], 'dark', reason: 'the live theme follows');
    // Additions are not in conflict, so they are kept.
    expect(server.live(ada.id, SyncKind.studyItem).single.id, 'ww2');
    expect(await db.syncDao.dirtyCount(), 0);
  });

  test(
    "the account still wins when the first sync fails and is retried",
    () async {
      accountPick('roman-history');
      server.failPulls = true;
      expect(await sync.flush(), SyncResult.failed);
      expect(await onDevice(), hasLength(3), reason: 'nothing lost on failure');
      server.failPulls = false;
      expect(await sync.flush(), SyncResult.ok);
      expect(onServer(), {'topic_pick:roman-history'});
      expect(await onDevice(), {'topic_pick:roman-history'});
    },
  );

  test('after the first sync, a newer local change wins as usual', () async {
    accountPick('roman-history');
    await sync.flush();
    await db.userStateDao.setInterests('topic_pick', ['ww2']);
    await sync.flush();
    expect(onServer(), {'topic_pick:ww2'});
  });

  test('the device-only onboarding keys never sync', () async {
    await db.settingsDao.write('onboarding_step', 'source');
    expect(await sync.flush(), SyncResult.ok);
    final ids = server.pushes.expand((p) => p).map((r) => r['id']);
    expect(ids, isNot(contains('onboarding_step')));
  });

  String? foundUsOnServer() =>
      server.record(ada.id, SyncKind.setting, 'found_us')?.data?['value']
          as String?;

  test('an answer given before sign-up uploads on the first sync', () async {
    await db.settingsDao.write(SettingKeys.foundUs, 'friend');
    expect(await sync.flush(), SyncResult.ok);
    expect(foundUsOnServer(), 'friend');
    expect(await db.syncDao.dirtyCount(), 0);
  });

  test("an account's earlier answer beats a newer local one", () async {
    server.put(ada.id, SyncKind.setting, 'found_us', {
      'value': 'youtube',
    }, before);
    await db.settingsDao.write(SettingKeys.foundUs, 'friend');
    expect(await sync.flush(), SyncResult.ok);
    expect(foundUsOnServer(), 'youtube');
    expect(await db.settingsDao.read(SettingKeys.foundUs), 'youtube');
  });

  test("the account's leaders beat ones picked before signing in", () async {
    server.put(ada.id, SyncKind.setting, 'picked_leaders', {
      'value': 'marcus-aurelius,julius-caesar',
    }, before);
    await db.settingsDao.write(SettingKeys.pickedLeaders, 'napoleon,ashoka');
    expect(await sync.flush(), SyncResult.ok);
    expect(
      await db.settingsDao.read(SettingKeys.pickedLeaders),
      'marcus-aurelius,julius-caesar',
    );
  });

  test('picked leaders reach a new account, the taps never do', () async {
    await db.settingsDao.write(SettingKeys.onboardingLeaders, 'napoleon');
    await db.settingsDao.write(SettingKeys.pickedLeaders, 'napoleon,ashoka');
    expect(await sync.flush(), SyncResult.ok);
    Map<String, dynamic>? sent(String key) =>
        server.record(ada.id, SyncKind.setting, key)?.data;
    expect(sent('picked_leaders'), {'value': 'napoleon,ashoka'});
    expect(sent('onboarding_leaders'), isNull);
  });

  test('last_sync_at stays empty until the first sync succeeds', () async {
    server.failPulls = true;
    await sync.flush();
    expect(await db.syncDao.stateValue(SyncStateKeys.lastSyncAt), isNull);
  });
}
