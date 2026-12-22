// Key ideas: every finished lesson leaves one behind. Read from the lessons
// themselves (their "key" block), so there is nothing extra to store.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:meta/meta.dart';

import '../../data/db/app_database.dart';
import '../../data/models/title.dart';
import '../../data/providers.dart';

@immutable
class Idea {
  const Idea({
    required this.title,
    required this.lesson,
    required this.lessonCount,
    required this.text,
  });

  final TitleSummary title;
  final Lesson lesson;
  final int lessonCount;

  /// The one thing to remember.
  final String text;
}

/// A saved idea is stored like a saved feed fact, under its lesson's id
/// ("ancient-greece.l04" next to "ancient-greece.f012"), so it syncs the same.
bool isIdeaId(String id) => RegExp(r'\.l\d+$').hasMatch(id);

/// Lesson ids whose idea is bookmarked.
final savedIdeaIdsProvider = Provider<Set<String>>(
  (ref) => {
    for (final r
        in ref.watch(feedStateProvider).value ?? const <FeedStateRow>[])
      if (r.saved && isIdeaId(r.factId)) r.factId,
  },
);

/// The key point of [lesson]; null in an old single-page lesson.
String? keyIdea(Lesson lesson) {
  for (final p in lesson.pages) {
    for (final b in p.blocks) {
      if (b.isKey && b.text.trim().isNotEmpty) return b.text.trim();
    }
  }
  return null;
}

Idea? ideaOf(TitleDetail detail, Lesson lesson) => switch (keyIdea(lesson)) {
  final text? => Idea(
    title: detail.summary,
    lesson: lesson,
    lessonCount: detail.lessons.length,
    text: text,
  ),
  null => null,
};

/// Ideas of every finished lesson, latest first. A topic that has not loaded
/// yet joins the list when it does.
final ideasProvider = Provider<List<Idea>>((ref) {
  final rows =
      [
        for (final r
            in ref.watch(progressProvider).value ??
                const <LessonProgressRow>[])
          if (r.completedAt != null) r,
      ]..sort((a, b) {
        final byTime = b.completedAt!.compareTo(a.completedAt!);
        return byTime != 0 ? byTime : b.lessonIndex.compareTo(a.lessonIndex);
      });
  final out = <Idea>[];
  for (final r in rows) {
    final detail = ref.watch(titleDetailProvider(r.titleId)).value;
    final lesson = detail?.lesson(r.lessonId);
    if (detail == null || lesson == null) continue;
    final idea = ideaOf(detail, lesson);
    if (idea != null) out.add(idea);
  }
  return out;
});
