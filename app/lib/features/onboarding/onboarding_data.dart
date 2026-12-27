// Onboarding choices (FLOW 2, CONTRACTS 6.1). Pure Dart: no Flutter, no I/O.
//
// The 12 leaders are tags only: there are no person pages in V1 and the
// person titles are not served yet. Each tag maps to the id of the served
// topic that tells that leader's story, so a pick seeds match % on a title
// that exists in the catalogue (topic ids and their `linked_title_ids` were
// checked against backend/data/titles). Written as `leader_pick` rows.
import 'package:meta/meta.dart';

@immutable
class LeaderTag {
  const LeaderTag(this.key, this.name, this.topicId);

  /// Stable slug of the person (the future person title id).
  final String key;
  final String name;

  /// The served topic this tag seeds.
  final String topicId;

  /// The bundled portrait, 2:3.
  String get portrait => 'assets/leaders/$key.webp';
}

abstract final class OnboardingLeaders {
  static const all = <LeaderTag>[
    LeaderTag('alexander-the-great', 'Alexander the Great', 'ancient-greece'),
    LeaderTag('julius-caesar', 'Julius Caesar', 'roman-history'),
    LeaderTag('cleopatra-vii', 'Cleopatra VII', 'ancient-egypt'),
    // Not linked from roman-history in the data yet (no person title exists
    // for him), but Rome is the only served topic that fits.
    LeaderTag('marcus-aurelius', 'Marcus Aurelius', 'roman-history'),
    LeaderTag('genghis-khan', 'Genghis Khan', 'mongol-empire'),
    // The topic is `napoleon`; the leader title `napoleon-bonaparte` is not
    // served, so the tag maps to the topic (CONTRACTS Q1).
    LeaderTag('napoleon', 'Napoleon', 'napoleon'),
    LeaderTag('ashoka', 'Ashoka', 'ancient-india'),
    LeaderTag(
      'shivaji-maharaj',
      'Chhatrapati Shivaji Maharaj',
      'maratha-empire',
    ),
    LeaderTag('ranjit-singh', 'Maharaja Ranjit Singh', 'sikh-history'),
    LeaderTag('elizabeth-i', 'Elizabeth I', 'british-empire'),
    LeaderTag('guru-gobind-singh-ji', 'Guru Gobind Singh Ji', 'sikh-history'),
    LeaderTag('maharana-pratap', 'Maharana Pratap', 'rajput-history'),
  ];

  static const min = 2;
  static const max = 3;

  /// The known leaders in a stored, comma separated list, in pick order.
  static List<String> parse(String? stored) => [
    for (final k in {...(stored ?? '').split(',')})
      if (byKey(k) != null) k,
  ];

  static LeaderTag? byKey(String key) {
    for (final l in all) {
      if (l.key == key) return l;
    }
    return null;
  }

  /// The `leader_pick` title ids for [keys], in pick order. Two leaders can
  /// share a topic (Caesar and Marcus Aurelius): that topic is stored once.
  static List<String> topicIds(Iterable<String> keys) {
    final out = <String>[];
    for (final k in keys) {
      final id = byKey(k)?.topicId;
      if (id != null && !out.contains(id)) out.add(id);
    }
    return out;
  }
}

abstract final class OnboardingInterests {
  static const min = 3;
  static const max = 5;
}

/// Lessons a day, with the time they take: a lesson is about 200 words, so
/// one to two minutes.
abstract final class OnboardingGoals {
  static const all = <int, String>{
    1: 'about 2 min',
    2: 'about 4 min',
    3: 'about 6 min',
  };

  static String label(int n) => n == 1 ? '1 lesson' : '$n lessons';
}

/// Answers to "How did you find us?", stored as [value].
enum FoundUs {
  friend('friend', 'A friend'),
  instagram('instagram', 'Instagram'),
  youtube('youtube', 'YouTube'),
  playStore('play_store', 'Play Store'),
  other('other', 'Somewhere else');

  const FoundUs(this.value, this.label);
  final String value;
  final String label;
}

/// The steps in order; [path] is the route.
enum OnboardingStep {
  story('/onboarding/story'),
  interests('/onboarding/interests'),
  leaders('/onboarding/leaders'),
  goal('/onboarding/goal'),
  theme('/onboarding/theme'),
  source('/onboarding/source'),
  ready('/onboarding/ready');

  const OnboardingStep(this.path);
  final String path;

  int get number => index + 1;
  static const total = 7;

  /// The step stored as [name]; the first one when unknown.
  static OnboardingStep byName(String? name) =>
      values.asNameMap()[name] ?? story;

  OnboardingStep? get next =>
      index + 1 < values.length ? values[index + 1] : null;
  OnboardingStep? get previous => index > 0 ? values[index - 1] : null;
}
