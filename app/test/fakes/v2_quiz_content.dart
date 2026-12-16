// The v2 roman-history sample (v2_content.dart) with quiz banks
// (LESSON_FORMAT 4.2): pair 1 has 6 mini questions, pair 2 has 4, pair 3
// has none yet, and the final bank has 12 (2 per lesson, listed out of
// lesson order so the test sees the app sort them).
import 'dart:convert';

import '../app_harness.dart';
import 'v2_content.dart';

const _title = 'roman-history';

String lessonId(int i) => '$_title.l0$i';

Map<String, dynamic> question({
  required String id,
  required String set,
  required int lesson,
  int page = 1,
}) => {
  'id': id,
  'title_id': _title,
  'lesson_id': lessonId(lesson),
  'prompt': 'Prompt $id?',
  'options': ['Right $id', 'Wrong A $id', 'Wrong B $id', 'Wrong C $id'],
  'correct_index': 0,
  'explanation': 'Explanation $id.',
  'difficulty': 'easy',
  'status': 'reviewed',
  'quiz_set': set,
  'page': page,
  'quote': 'Quote $id',
};

List<Map<String, dynamic>> v2Quiz() => [
  for (final (i, l) in [(1, 1), (2, 1), (3, 2), (4, 2), (5, 1), (6, 2)])
    question(id: '$_title.m1$i', set: 'mini', lesson: l, page: i.isOdd ? 1 : 2),
  for (final (i, l) in [(1, 3), (2, 4), (3, 3), (4, 4)])
    question(id: '$_title.m2$i', set: 'mini', lesson: l),
  // Final bank, deliberately not in lesson order.
  for (final l in [6, 5, 4, 3, 2, 1])
    for (final p in [2, 1])
      question(id: '$_title.f$l$p', set: 'final', lesson: l, page: p),
];

class V2QuizDevSource extends SyncDevSource {
  @override
  Future<String> titleJson(String id) {
    if (id != _title) return super.titleJson(id);
    final j = v2RomanHistory()..['quiz'] = v2Quiz();
    return Future.value(jsonEncode(j));
  }
}
