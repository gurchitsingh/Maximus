// Learn from a Leader (docs/LEADERS_CONTRACT.md). Unknown fields are ignored,
// so the data can grow without breaking an older app.
import 'package:meta/meta.dart';

typedef Json = Map<String, dynamic>;

/// The lesson a line of history comes from.
@immutable
class LessonRef {
  const LessonRef(this.titleId, this.index);

  factory LessonRef.fromJson(Json j) =>
      LessonRef(j['title_id'] as String, j['index'] as int);

  static LessonRef? maybe(Object? j) =>
      j is Json ? LessonRef.fromJson(j) : null;

  final String titleId;

  /// 1-based, as in the title's own lessons.
  final int index;
}

/// One leader in the hub.
@immutable
class LeaderSummary {
  const LeaderSummary({
    required this.id,
    required this.name,
    required this.voice,
    required this.ready,
    required this.hook,
    required this.chapterCount,
  });

  factory LeaderSummary.fromJson(Json j) => LeaderSummary(
    id: j['id'] as String,
    name: j['name'] as String,
    voice: j['voice'] as String? ?? 'leader',
    ready: j['ready'] as bool? ?? false,
    hook: j['hook'] as String? ?? '',
    chapterCount: j['chapter_count'] as int? ?? 0,
  );

  /// The onboarding key, e.g. `napoleon` (OnboardingLeaders).
  final String id;
  final String name;

  /// `leader`: the chat answers as them. `max`: Max answers from their life.
  final String voice;

  /// False shows "Coming soon".
  final bool ready;
  final String hook;
  final int chapterCount;

  String get portrait => 'assets/leaders/$id.webp';
}

@immutable
class ProblemMatch {
  const ProblemMatch(this.leaderId, this.line, this.lesson, [this.also]);

  factory ProblemMatch.fromJson(Json j) => ProblemMatch(
    j['leader_id'] as String,
    j['line'] as String,
    LessonRef.maybe(j['lesson']),
    LessonRef.maybe(j['also']),
  );

  final String leaderId;
  final String line;
  final LessonRef? lesson;

  /// A second lesson, when the line needs two.
  final LessonRef? also;
}

/// "Start from my problem".
@immutable
class LeaderProblem {
  const LeaderProblem(this.id, this.text, this.matches);

  factory LeaderProblem.fromJson(Json j) => LeaderProblem(
    j['id'] as String,
    j['text'] as String,
    _list(j['matches'], ProblemMatch.fromJson),
  );

  final String id;
  final String text;
  final List<ProblemMatch> matches;
}

/// "Two leaders, one problem".
@immutable
class LeaderPair {
  const LeaderPair({
    required this.id,
    required this.question,
    required this.a,
    required this.b,
    required this.rows,
  });

  factory LeaderPair.fromJson(Json j) => LeaderPair(
    id: j['id'] as String,
    question: j['question'] as String,
    a: j['a'] as String,
    b: j['b'] as String,
    rows: [
      for (final r in j['rows'] as List)
        (
          label: (r as Json)['label'] as String,
          a: r['a'] as String,
          b: r['b'] as String,
        ),
    ],
  );

  final String id;
  final String question;

  /// Leader ids.
  final String a;
  final String b;
  final List<({String label, String a, String b})> rows;
}

/// GET /v1/leaders.
@immutable
class LeadersIndex {
  const LeadersIndex(this.leaders, this.problems, this.pairs);

  factory LeadersIndex.fromJson(Json j) => LeadersIndex(
    _list(j['leaders'], LeaderSummary.fromJson),
    _list(j['problems'], LeaderProblem.fromJson),
    _list(j['pairs'], LeaderPair.fromJson),
  );

  final List<LeaderSummary> leaders;
  final List<LeaderProblem> problems;
  final List<LeaderPair> pairs;

  LeaderSummary? leader(String id) {
    for (final l in leaders) {
      if (l.id == id) return l;
    }
    return null;
  }
}

enum LeaderCardType {
  story,

  /// "What would you do?": [LeaderCard.options]. The next card is a reveal.
  choice,
  reveal,

  /// What not to copy.
  cost,

  /// Something to do today: [LeaderCard.take].
  tryToday,
}

@immutable
class LeaderCard {
  const LeaderCard({
    required this.id,
    required this.type,
    required this.image,
    required this.title,
    required this.body,
    this.big,
    this.take,
    this.options = const [],
    this.did,
    this.lesson,
    this.also,
  });

  factory LeaderCard.fromJson(Json j) => LeaderCard(
    id: j['id'] as String,
    type: switch (j['type']) {
      'choice' => LeaderCardType.choice,
      'reveal' => LeaderCardType.reveal,
      'cost' => LeaderCardType.cost,
      'try' => LeaderCardType.tryToday,
      _ => LeaderCardType.story,
    },
    image: j['image'] as String,
    title: j['title'] as String,
    body: j['body'] as String? ?? '',
    big: j['big'] as String?,
    take: j['take'] as String?,
    options: [for (final o in j['options'] as List? ?? const []) o as String],
    did: j['did'] as int?,
    lesson: LessonRef.maybe(j['lesson']),
    also: LessonRef.maybe(j['also']),
  );

  final String id;
  final LeaderCardType type;

  /// A StoryImage reference: `leader:`, `scene:` or `topic:` and a name.
  final String image;
  final String title;

  /// Checked history only.
  final String body;

  /// A year or a number shown large.
  final String? big;

  /// Our advice, never history: "Our take", or "Try today" on a try card.
  final String? take;
  final List<String> options;

  /// Index in [options] of what the leader really did.
  final int? did;
  final LessonRef? lesson;

  /// A second lesson, when the card's history needs two.
  final LessonRef? also;
}

@immutable
class LeaderChapter {
  const LeaderChapter(this.id, this.name, this.cards);

  factory LeaderChapter.fromJson(Json j) => LeaderChapter(
    j['id'] as String,
    j['name'] as String,
    _list(j['cards'], LeaderCard.fromJson),
  );

  /// `who`, `rise`, `keep`, `overcome`, `yours`.
  final String id;
  final String name;
  final List<LeaderCard> cards;
}

/// GET /v1/leaders/{id}.
@immutable
class Leader {
  const Leader({
    required this.id,
    required this.name,
    required this.voice,
    required this.titleId,
    required this.hook,
    required this.chapters,
    required this.sources,
  });

  factory Leader.fromJson(Json j) => Leader(
    id: j['id'] as String,
    name: j['name'] as String,
    voice: j['voice'] as String? ?? 'leader',
    titleId: j['title_id'] as String,
    hook: j['hook'] as String,
    chapters: _list(j['chapters'], LeaderChapter.fromJson),
    sources: [
      for (final s in j['sources'] as List? ?? const [])
        (name: (s as Json)['name'] as String, url: s['url'] as String),
    ],
  );

  final String id;
  final String name;
  final String voice;
  final String titleId;
  final String hook;
  final List<LeaderChapter> chapters;
  final List<({String name, String url})> sources;

  String get portrait => 'assets/leaders/$id.webp';
}

List<T> _list<T>(Object? list, T Function(Json) parse) => [
  for (final x in list as List? ?? const []) parse(x as Json),
];
