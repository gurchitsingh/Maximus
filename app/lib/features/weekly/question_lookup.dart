// Finds a quiz question and its lesson again from the question's id.
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/title.dart';
import '../../data/providers.dart';

typedef FoundQuestion = ({
  QuizQuestion question,
  Lesson? lesson,
  TitleSummary title,
});

/// Null when the question or its topic has left the app. Question ids start
/// with their topic's id: `sikh-history.q012`.
final questionProvider = FutureProvider.family<FoundQuestion?, String>((
  ref,
  id,
) async {
  final titleId = id.split('.').first;
  final catalogue = await ref.watch(catalogueProvider.future);
  if (catalogue.title(titleId) == null) return null;
  final d = await ref.watch(titleDetailProvider(titleId).future);
  for (final q in d.quiz) {
    if (q.id != id) continue;
    final lessonId = q.lessonId;
    return (
      question: q,
      lesson: lessonId == null ? null : d.lesson(lessonId),
      title: d.summary,
    );
  }
  return null;
}, retry: (_, _) => null);

/// Before trying again: a failed catalogue or topic is fetched anew.
void refetchQuestions(WidgetRef ref) {
  ref.invalidate(catalogueProvider);
  ref.invalidate(titleDetailProvider);
  ref.invalidate(questionProvider);
}
