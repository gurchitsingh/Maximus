// Catalogue and title loading with the drift content cache (CONTRACTS 3.6).
import 'dart:async';
import 'dart:convert';

import '../db/app_database.dart';
import '../models/catalogue.dart';
import '../models/title.dart';
import 'content_source.dart';

class ContentRepository {
  ContentRepository(
    this.db,
    this.source, {
    this.cachedWait = const Duration(seconds: 8),
  });

  /// How long a fetch may take before an existing cached copy is used instead,
  /// so a waking server does not hold up saved content.
  final Duration cachedWait;

  final AppDatabase db;
  final ContentSource source;

  /// Fresh catalogue from the source, stored in `cached_docs['catalogue']`;
  /// the cached copy when the source fails.
  Future<Catalogue> catalogue() async {
    final saved = await db.contentCacheDao.doc('catalogue');
    try {
      final fetch = source.catalogueJson();
      final body = await (saved == null ? fetch : fetch.timeout(cachedWait));
      final parsed = Catalogue.fromJson(
        jsonDecode(body) as Map<String, dynamic>,
      );
      await db.contentCacheDao.putDoc('catalogue', body);
      return parsed;
    } catch (_) {
      final cached = await db.contentCacheDao.doc('catalogue');
      if (cached == null) rethrow;
      return Catalogue.fromJson(
        jsonDecode(cached.payload) as Map<String, dynamic>,
      );
    }
  }

  /// "Open a title" (3.6): a cached copy that is the catalogue's edition
  /// ([_isCurrent]) is used as is; otherwise fetch, cache whole, return.
  /// A failed or slow fetch falls back to an older cached copy: [onStale] is
  /// then called, and [onLate] if the slow fetch still arrives (and is
  /// cached) afterwards.
  Future<TitleDetail> title(
    String id, {
    int? catalogueVersion,
    DateTime? updatedAt,
    void Function()? onStale,
    void Function()? onLate,
  }) async {
    final cached = await _cached(id);
    if (cached == null) return _store(id, await source.titleJson(id));
    if (_isCurrent(cached, catalogueVersion, updatedAt)) return cached;
    final fetch = source.titleJson(id).then((body) => _store(id, body));
    try {
      return await fetch.timeout(cachedWait);
    } on TimeoutException {
      unawaited(fetch.then((_) => onLate?.call(), onError: (_) {}));
    } catch (_) {
      // Offline or a server error: the older copy below.
    }
    onStale?.call();
    return cached;
  }

  /// The cached copy; null when there is none or it does not parse.
  Future<TitleDetail?> _cached(String id) async {
    final row = await db.contentCacheDao.title(id);
    if (row == null) return null;
    try {
      return _parse(row.payload);
    } catch (_) {
      return null;
    }
  }

  Future<TitleDetail> _store(String id, String body) async {
    final detail = _parse(body);
    await db.contentCacheDao.putTitle(
      titleId: id,
      payload: body,
      contentVersion: detail.summary.contentVersion,
    );
    return detail;
  }

  /// Whether [cached] is the edition the catalogue describes. Versions are
  /// compared for equality, with the import date: a rebuilt server database
  /// counts from 1 again, so new content can carry the same or a lower
  /// version than the cached copy.
  static bool _isCurrent(TitleDetail cached, int? version, DateTime? updated) =>
      (version == null || cached.summary.contentVersion == version) &&
      (updated == null || cached.summary.updatedAt.isAtSameMomentAs(updated));

  /// "Stale titles" (3.6): refetch, in the background and at most
  /// [parallel] at once, every cached title in [ids] that is not the
  /// catalogue's edition ([_isCurrent]). Uncached titles wait
  /// until they are opened. Returns how many were refreshed.
  Future<int> refreshStale(
    Catalogue catalogue,
    Iterable<String> ids, {
    int parallel = 3,
  }) async {
    final queue = <TitleSummary>[];
    for (final id in ids.toSet()) {
      final summary = catalogue.title(id);
      final cached = await _cached(id);
      if (summary != null &&
          cached != null &&
          !_isCurrent(cached, summary.contentVersion, summary.updatedAt)) {
        queue.add(summary);
      }
    }
    var refreshed = 0;
    Future<void> worker() async {
      while (queue.isNotEmpty) {
        final next = queue.removeAt(0);
        try {
          final t = await title(
            next.id,
            catalogueVersion: next.contentVersion,
            updatedAt: next.updatedAt,
          );
          if (_isCurrent(t, next.contentVersion, next.updatedAt)) refreshed++;
        } catch (_) {
          // Offline: the cached copy keeps working.
        }
      }
    }

    await Future.wait([for (var i = 0; i < parallel; i++) worker()]);
    return refreshed;
  }

  TitleDetail _parse(String body) =>
      TitleDetail.fromJson(jsonDecode(body) as Map<String, dynamic>);
}
