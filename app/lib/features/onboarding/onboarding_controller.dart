// Picks made during onboarding. Held in memory while the person moves
// between steps, and written to the `interests` table (which syncs) when
// they leave the step, so the matches screen and Home see them at once.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:meta/meta.dart';

import '../../data/db/tables/user_tables.dart' show SettingKeys;
import '../../data/providers.dart';
import 'onboarding_data.dart';

@immutable
class OnboardingPicks {
  const OnboardingPicks({this.topics = const [], this.leaders = const []});

  /// Topic title ids, in pick order.
  final List<String> topics;

  /// [LeaderTag.key]s, in pick order.
  final List<String> leaders;

  OnboardingPicks copyWith({List<String>? topics, List<String>? leaders}) =>
      OnboardingPicks(
        topics: topics ?? this.topics,
        leaders: leaders ?? this.leaders,
      );
}

class OnboardingController extends Notifier<OnboardingPicks> {
  @override
  OnboardingPicks build() => const OnboardingPicks();

  /// Adds or removes [id]. Returns false when it is refused because five
  /// are already picked.
  bool toggleTopic(String id) {
    final t = [...state.topics];
    if (t.remove(id)) {
      state = state.copyWith(topics: t);
      return true;
    }
    if (t.length >= OnboardingInterests.max) return false;
    state = state.copyWith(topics: [...t, id]);
    return true;
  }

  bool toggleLeader(String key) {
    final l = [...state.leaders];
    if (l.remove(key)) {
      state = state.copyWith(leaders: l);
      return true;
    }
    if (l.length >= OnboardingLeaders.max) return false;
    state = state.copyWith(leaders: [...l, key]);
    return true;
  }

  Future<void> saveTopics() => ref
      .read(databaseProvider)
      .userStateDao
      .setInterests('topic_pick', state.topics);

  Future<void> saveLeaders() => ref
      .read(databaseProvider)
      .userStateDao
      .setInterests('leader_pick', OnboardingLeaders.topicIds(state.leaders));

  /// Marks onboarding done (stored locally, synced). The router then leaves
  /// the onboarding routes for Home on its own.
  Future<void> finish() => ref
      .read(databaseProvider)
      .settingsDao
      .write(SettingKeys.onboardingDone, 'true');
}

final onboardingProvider =
    NotifierProvider<OnboardingController, OnboardingPicks>(
      OnboardingController.new,
    );
