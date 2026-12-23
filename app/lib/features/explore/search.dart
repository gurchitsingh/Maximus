// Topic search over the catalogue on the phone: works offline. Pure Dart.
import '../../data/models/title.dart';

String _plain(String s) =>
    s.toLowerCase().replaceAll(RegExp(r"[^\p{L}\p{N}\s]", unicode: true), ' ');

/// Titles matching every word of [query]. A name that starts with the query
/// comes first, then other name matches, then matches in the description;
/// catalogue order within each.
List<TitleSummary> searchTitles(List<TitleSummary> titles, String query) {
  final q = _plain(query).trim().replaceAll(RegExp(r'\s+'), ' ');
  if (q.isEmpty) return const [];
  final words = q.split(' ');
  final ranked = <(int, int, TitleSummary)>[];
  for (final (i, t) in titles.indexed) {
    final name = _plain('${t.name} ${t.subtitle ?? ''}');
    final rest = _plain('${t.brief} ${t.themes.join(' ')} ${t.region} ${t.era}');
    final int rank;
    if (name.trimLeft().startsWith(q)) {
      rank = 0;
    } else if (words.every(name.contains)) {
      rank = 1;
    } else if (words.every((w) => name.contains(w) || rest.contains(w))) {
      rank = 2;
    } else {
      continue;
    }
    ranked.add((rank, i, t));
  }
  ranked.sort((a, b) => a.$1 != b.$1 ? a.$1 - b.$1 : a.$2 - b.$2);
  return [for (final r in ranked) r.$3];
}
