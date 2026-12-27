// The leaders chosen in onboarding, as leader ids in pick order.
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/db/app_database.dart';
import '../../data/providers.dart';
import '../onboarding/onboarding_data.dart';

/// The synced picks; else the keys tapped on this device. An account from
/// before the leaders were synced has only the topic each leader maps to,
/// so there the first leader of that topic stands in.
final pickedLeaderIdsProvider = Provider<List<String>>((ref) {
  final settings = ref.watch(settingsMapProvider).value;
  for (final key in [
    SettingKeys.pickedLeaders,
    SettingKeys.onboardingLeaders,
  ]) {
    final leaders = OnboardingLeaders.parse(settings?[key]);
    if (leaders.isNotEmpty) return leaders;
  }
  return [
    for (final i in ref.watch(interestsProvider).value ?? const <InterestRow>[])
      if (i.kind == 'leader_pick')
        ?OnboardingLeaders.all
            .where((l) => l.topicId == i.titleId)
            .firstOrNull
            ?.key,
  ];
});
