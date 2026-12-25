// What the person did in the new features (docs/LEADERS_CONTRACT.md 4):
// chapters finished, habits tried, weekly tests, ideas asked again.
// Screens use [recordStoreProvider] and never touch the database for this.
import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter/widgets.dart' show StringCharacters;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:meta/meta.dart';

import '../db/app_database.dart';
import '../db/daos/settings_dao.dart' show stampAfter;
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

/// Keeps records in the `records` table, which syncs (CONTRACTS 15).
/// Rows can hold private notes: never log them.
class DriftRecordStore implements RecordStore {
  DriftRecordStore(this.db);

  final AppDatabase db;

  /// The longest note the server takes, in code points.
  static const maxNote = 500;

  Expression<bool> _is(RecordKind kind, String key) =>
      db.records.kind.equals(kind.value) & db.records.key.equals(key);

  @override
  Stream<List<StoredRecord>> watch(RecordKind kind) =>
      (db.select(db.records)
            ..where((t) => t.kind.equals(kind.value) & t.deleted.not())
            ..orderBy([(t) => OrderingTerm.asc(t.rowId)]))
          .watch()
          .map(
            (rows) => [
              for (final r in rows)
                StoredRecord(
                  r.key,
                  jsonDecode(r.data) as Map<String, dynamic>,
                  r.updatedAt,
                ),
            ],
          );

  @override
  Future<void> put(
    RecordKind kind,
    String key, [
    Map<String, dynamic> data = const {},
  ]) => db.transaction(() async {
    final old = await _row(kind, key);
    await db
        .into(db.records)
        .insertOnConflictUpdate(
          RecordsCompanion.insert(
            kind: kind.value,
            key: key,
            data: jsonEncode(_fit(data)),
            updatedAt: Value(stampAfter(db.clock(), old?.updatedAt)),
            deleted: const Value(false),
            dirty: const Value(true),
          ),
        );
  });

  /// A tombstone until the server has it, with the data gone at once.
  @override
  Future<void> remove(RecordKind kind, String key) => db.transaction(() async {
    final old = await _row(kind, key);
    if (old == null || old.deleted) return;
    await (db.update(db.records)..where((_) => _is(kind, key))).write(
      RecordsCompanion(
        data: const Value('{}'),
        updatedAt: Value(stampAfter(db.clock(), old.updatedAt)),
        deleted: const Value(true),
        dirty: const Value(true),
      ),
    );
  });

  Future<RecordRow?> _row(RecordKind kind, String key) =>
      (db.select(db.records)..where((_) => _is(kind, key))).getSingleOrNull();

  /// Cuts a note that is too long between whole characters. A text field
  /// counts one emoji as one, the server may count it as several, and a
  /// refused note would silently never reach the account.
  static Map<String, dynamic> _fit(Map<String, dynamic> data) {
    final note = data['note'];
    if (note is! String || note.runes.length <= maxNote) return data;
    final out = StringBuffer();
    var n = 0;
    for (final c in note.characters) {
      n += c.runes.length;
      if (n > maxNote) break;
      out.write(c);
    }
    return {...data, 'note': out.toString()};
  }
}

/// The first name of this store. Other branches still use it in tests.
typedef SettingsRecordStore = DriftRecordStore;

final recordStoreProvider = Provider<RecordStore>(
  (ref) => DriftRecordStore(ref.watch(databaseProvider)),
);

final recordsProvider = StreamProvider.family<List<StoredRecord>, RecordKind>(
  (ref, kind) => ref.watch(recordStoreProvider).watch(kind),
);
