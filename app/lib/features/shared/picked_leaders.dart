// The leaders chosen in onboarding, as leader ids in pick order.
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/db/app_database.dart';
import '../../data/providers.dart';
import '../onboarding/onboarding_data.dart';

/// The keys tapped on this device; on another device only the topic each
/// leader maps to is synced, so the first leader of that topic stands in.
final pickedLeaderIdsProvider = Provider<List<String>>((ref) {
  final stored =
      ref.watch(settingsMapProvider).value?[SettingKeys.onboardingLeaders] ??
      '';
  final keys = [
    for (final k in stored.split(','))
      if (OnboardingLeaders.byKey(k) != null) k,
  ];
  if (keys.isNotEmpty) return keys;
  return [
    for (final i in ref.watch(interestsProvider).value ?? const <InterestRow>[])
      if (i.kind == 'leader_pick')
        ?OnboardingLeaders.all
            .where((l) => l.topicId == i.titleId)
            .firstOrNull
            ?.key,
  ];
});
