// What the person did in the new features (docs/LEADERS_CONTRACT.md 4):
// chapters finished, habits tried, weekly tests, ideas asked again.
// Screens use [recordStoreProvider] and never touch the database for this.
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:meta/meta.dart';

import '../db/app_database.dart';
import '../providers.dart';

enum RecordKind {
  /// Key `<leaderId>.<chapterId>`. Data `{}`.
  chapter('leader_chapter'),

  /// Key `<leaderId>.<cardId>`. Data `{status: new|worked|not_yet, note}`.
  habit('leader_habit'),

  /// Key = pair id. Data `{leader_id}`.
  pairChoice('leader_pair'),

  /// Key = the Monday, `2026-12-21`. Data in the contract.
  weeklyTest('weekly_test'),

  /// Key = question id. Data `{box, due}`.
  recall('recall');

  const RecordKind(this.value);
  final String value;
}

@immutable
class StoredRecord {
  const StoredRecord(this.key, this.data, this.updatedAt);

  final String key;
  final Map<String, dynamic> data;

  /// UTC.
  final DateTime updatedAt;
}

abstract interface class RecordStore {
  Stream<List<StoredRecord>> watch(RecordKind kind);

  /// Adds the record or replaces it.
  Future<void> put(
    RecordKind kind,
    String key, [
    Map<String, dynamic> data = const {},
  ]);

  Future<void> remove(RecordKind kind, String key);
}

/// Keeps records in the settings table, on this device only. The saved
/// progress session replaces it with a table that syncs.
class SettingsRecordStore implements RecordStore {
  SettingsRecordStore(this.db);

  final AppDatabase db;

  static String _key(RecordKind kind, String key) => 'rec:${kind.value}:$key';

  @override
  Stream<List<StoredRecord>> watch(RecordKind kind) {
    final prefix = _key(kind, '');
    return db.settingsDao.watchAll().map(
      (all) => [
        for (final MapEntry(:key, :value) in all.entries)
          if (key.startsWith(prefix)) _parse(key.substring(prefix.length), value),
      ],
    );
  }

  static StoredRecord _parse(String key, String value) {
    final j = jsonDecode(value) as Map<String, dynamic>;
    return StoredRecord(
      key,
      j['data'] as Map<String, dynamic>,
      DateTime.fromMillisecondsSinceEpoch(j['at'] as int, isUtc: true),
    );
  }

  @override
  Future<void> put(
    RecordKind kind,
    String key, [
    Map<String, dynamic> data = const {},
  ]) => db.settingsDao.write(
    _key(kind, key),
    jsonEncode({
      'at': db.clock().toUtc().millisecondsSinceEpoch,
      'data': data,
    }),
  );

  @override
  Future<void> remove(RecordKind kind, String key) => (db.delete(
    db.settings,
  )..where((t) => t.key.equals(_key(kind, key)))).go();
}

final recordStoreProvider = Provider<RecordStore>(
  (ref) => SettingsRecordStore(ref.watch(databaseProvider)),
);

final recordsProvider = StreamProvider.family<List<StoredRecord>, RecordKind>(
  (ref, kind) => ref.watch(recordStoreProvider).watch(kind),
);
