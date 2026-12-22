// What "Continue" points at, shared by Home and Library: which title, and
// opening that title's next journey node.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/db/app_database.dart';
import '../../data/providers.dart';
import '../../data/sync/sync_providers.dart';
import '../journey/journey_screen.dart';
import '../quiz/quiz_providers.dart';

bool _loading(AsyncValue<Object?> v) => !v.hasValue && !v.hasError;

/// True while [continueTitleId] could still change its answer because what it
/// reads has not arrived: saved picks and progress, a journey it needs to
/// skip a finished title, or the first pull on a fresh device. Show a
/// placeholder meanwhile, never a title that may be replaced.
bool continuePending(WidgetRef ref, Iterable<String> ids) {
  // Watch all of them, so they load side by side.
  final saved = [
    ref.watch(progressProvider),
    ref.watch(studyListProvider),
    ref.watch(interestsProvider),
    ref.watch(ratingsProvider),
    ref.watch(feedStateProvider),
    ref.watch(quizResultsProvider),
  ];
  final sync = ref.watch(syncStatusProvider);
  // Offline, a fresh device stays "hydrating": only wait while it runs.
  if (saved.any(_loading) || (sync.hydrating && sync.running)) return true;

  final target = continueTitleId(ref, ids);
  final rows = ref.watch(progressProvider).value ?? const <LessonProgressRow>[];
  final opened = {for (final r in rows) r.titleId};
  // Finished titles ahead of the target are skipped only once their journey
  // is known to have nothing left.
  for (final id in {...opened.where(ids.toSet().contains), ...ids}) {
    if (opened.contains(id) &&
        ref.watch(titleProgressProvider(id)).finished &&
        _loading(ref.watch(journeyProvider(id)))) {
      return true;
    }
    if (id == target) break;
  }
  return false;
}

/// The first of [ids] that is in the catalogue and has a next step. Titles
/// the person has opened come first, newest first, so Continue stays on what
/// they were reading. A title with every lesson read still counts while a
/// quiz or the final test is left.
String? continueTitleId(WidgetRef ref, Iterable<String> ids) {
  final c = ref.watch(catalogueProvider).value;
  if (c == null) return null;
  final rows = ref.watch(progressProvider).value ?? const <LessonProgressRow>[];
  final candidates = ids.toSet();
  final opened = {
    for (final r in rows)
      if (candidates.contains(r.titleId)) r.titleId,
  };
  for (final id in {...opened, ...candidates}) {
    final t = c.title(id);
    if (t == null || t.lessonCount == 0) continue;
    if (ref.watch(titleProgressProvider(id)).finished &&
        (!opened.contains(id) ||
            ref.watch(journeyProvider(id)).value?.next == null)) {
      continue;
    }
    return id;
  }
  return null;
}

/// Opens the next journey node of [titleId]. Without one (the lessons could
/// not load) it opens the journey map, which explains why and offers a retry.
void openContinue(BuildContext context, WidgetRef ref, String titleId) {
  final next = ref.read(journeyProvider(titleId)).value?.next;
  if (next == null) {
    openJourney(context, titleId);
  } else {
    openJourneyNode(context, titleId, next);
  }
}
