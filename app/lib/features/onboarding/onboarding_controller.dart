// Picks made during onboarding, before or after signing in. Every tap is
// stored on the device, so closing the app loses nothing. Leaving a step
// writes its picks to the `interests` table, which match % reads and which
// syncs once there is an account.
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:meta/meta.dart';

import '../../data/db/tables/user_tables.dart' show SettingKeys;
import '../../data/providers.dart';
import '../auth/auth_redirect.dart';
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
  late Future<void> _restored;

  @override
  OnboardingPicks build() {
    _restored = _restore();
    return const OnboardingPicks();
  }

  /// The taps of an earlier run of the app.
  Future<void> _restore() async {
    final s = await ref.read(databaseProvider).settingsDao.readAll();
    List<String> list(String key) => [
      for (final v in (s[key] ?? '').split(','))
        if (v.isNotEmpty) v,
    ];
    // A tap that came first wins over the stored copy.
    if (ref.mounted && state.topics.isEmpty && state.leaders.isEmpty) {
      state = OnboardingPicks(
        topics: list(SettingKeys.onboardingTopics),
        leaders: OnboardingLeaders.parse(
          s[SettingKeys.onboardingLeaders] ?? s[SettingKeys.pickedLeaders],
        ),
      );
    }
  }

  void _set(OnboardingPicks picks) {
    state = picks;
    final dao = ref.read(databaseProvider).settingsDao;
    unawaited(dao.write(SettingKeys.onboardingTopics, picks.topics.join(',')));
    unawaited(
      dao.write(SettingKeys.onboardingLeaders, picks.leaders.join(',')),
    );
  }

  /// Where "Get started" goes: the step the person was on, or Sign up when
  /// they had finished.
  Future<String> resumePath() async {
    await _restored;
    final s = await ref.read(databaseProvider).settingsDao.readAll();
    return s[SettingKeys.onboardingDone] == 'true'
        ? AuthPaths.signUp
        : OnboardingStep.byName(s[SettingKeys.onboardingStep]).path;
  }

  /// Remembers the step on screen, for [resumePath].
  Future<void> saveStep(OnboardingStep step) => ref
      .read(databaseProvider)
      .settingsDao
      .write(SettingKeys.onboardingStep, step.name);

  Future<void> saveGoal(int lessons) => ref
      .read(databaseProvider)
      .settingsDao
      .write(SettingKeys.dailyGoal, '$lessons');

  Future<void> saveFoundUs(FoundUs answer) => ref
      .read(databaseProvider)
      .settingsDao
      .write(SettingKeys.foundUs, answer.value);

  /// Adds or removes [id]. Returns false when it is refused because five
  /// are already picked.
  bool toggleTopic(String id) {
    final t = [...state.topics];
    if (t.remove(id)) {
      _set(state.copyWith(topics: t));
      return true;
    }
    if (t.length >= OnboardingInterests.max) return false;
    _set(state.copyWith(topics: [...t, id]));
    return true;
  }

  bool toggleLeader(String key) {
    final l = [...state.leaders];
    if (l.remove(key)) {
      _set(state.copyWith(leaders: l));
      return true;
    }
    if (l.length >= OnboardingLeaders.max) return false;
    _set(state.copyWith(leaders: [...l, key]));
    return true;
  }

  Future<void> saveTopics() => ref
      .read(databaseProvider)
      .userStateDao
      .setInterests('topic_pick', state.topics);

  /// The topic of each leader for match %, and the leaders themselves,
  /// which two leaders of one topic would otherwise lose.
  Future<void> saveLeaders() async {
    final leaders = state.leaders;
    final db = ref.read(databaseProvider);
    await db.userStateDao.setInterests(
      'leader_pick',
      OnboardingLeaders.topicIds(leaders),
    );
    await db.settingsDao.write(SettingKeys.pickedLeaders, leaders.join(','));
  }

  /// Marks onboarding done (stored locally, synced). Signed in, the router
  /// then leaves the onboarding routes for Home on its own.
  Future<void> finish() async {
    final dao = ref.read(databaseProvider).settingsDao;
    // Skipping the goal keeps the gentlest one.
    if (await dao.read(SettingKeys.dailyGoal) == null) await saveGoal(1);
    await dao.write(SettingKeys.onboardingDone, 'true');
  }

  /// The first launch again, from its first page.
  Future<void> startOver() async {
    await saveStep(OnboardingStep.story);
    await ref
        .read(databaseProvider)
        .settingsDao
        .write(SettingKeys.onboardingDone, 'false');
  }
}

final onboardingProvider =
    NotifierProvider<OnboardingController, OnboardingPicks>(
      OnboardingController.new,
    );

/// True while a finished account is asked for its leaders: only the leaders
/// step shows, then Home. In memory only, so `onboarding_done` stays true
/// and other phones notice nothing.
class LeadersOnly extends Notifier<bool> {
  int _run = 0;
  bool _adopted = false;

  @override
  bool build() => false;

  /// [ready]: signed in, onboarding finished and the account pulled at
  /// least once. Reads the database itself, so no late stream can make an
  /// account with leaders look like one without. The latest call wins.
  Future<void> check({required bool ready}) async {
    final run = ++_run;
    final needed = ready && await _needed();
    if (ref.mounted && run == _run && state != needed) state = needed;
  }

  Future<bool> _needed() async {
    final db = ref.read(databaseProvider);
    final s = await db.settingsDao.readAll();
    bool enough(int n) => n >= OnboardingLeaders.min;
    if (enough(OnboardingLeaders.parse(s[SettingKeys.pickedLeaders]).length)) {
      return false;
    }
    // Already asking: the taps so far must not end it before Continue.
    if (state) return true;
    // Picked on this phone before the leaders were synced.
    final tapped = OnboardingLeaders.parse(s[SettingKeys.onboardingLeaders]);
    if (enough(tapped.length)) {
      if (!_adopted) {
        _adopted = true;
        await db.settingsDao.writeIfAbsent(
          SettingKeys.pickedLeaders,
          tapped.take(OnboardingLeaders.max).join(','),
        );
      }
      return false;
    }
    // Picked on another phone back then: one topic per leader is known.
    final picks = await db.select(db.interests).get();
    return !enough(
      picks.where((i) => i.kind == 'leader_pick' && !i.deleted).length,
    );
  }
}

final leadersOnlyProvider = NotifierProvider<LeadersOnly, bool>(
  LeadersOnly.new,
);
