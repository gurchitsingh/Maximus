// Badges, worked out from reading history. Pure Dart and nothing stored: a
// badge can never disagree with the lessons that earned it.

/// What the badges look at.
class ReadingStats {
  const ReadingStats({
    this.lessons = 0,
    this.topicsStarted = 0,
    this.topicsFinished = 0,
    this.quizzes = 0,
    this.perfectQuizzes = 0,
    this.savedFacts = 0,
    this.bestStreak = 0,
  });

  final int lessons;
  final int topicsStarted;
  final int topicsFinished;
  final int quizzes;
  final int perfectQuizzes;
  final int savedFacts;
  final int bestStreak;
}

enum Achievement {
  firstLesson('First page', 'Read your first lesson', 1),
  threeDays('Three in a row', 'Read on 3 days running', 3),
  tenLessons('Ten lessons', 'Read 10 lessons', 10),
  firstQuiz('Pop quiz', 'Finish a quiz', 1),
  perfectQuiz('Full marks', 'Get every answer in a quiz right', 1),
  threeTopics('Time traveller', 'Start 3 topics', 3),
  week('Whole week', 'Read on 7 days running', 7),
  firstTopic('Start to finish', 'Read every lesson of a topic', 1),
  collector('Collector', 'Save 10 facts', 10),
  fiftyLessons('Fifty lessons', 'Read 50 lessons', 50);

  const Achievement(this.label, this.how, this.goal);

  final String label;

  /// How to earn it, as an instruction.
  final String how;
  final int goal;

  int progress(ReadingStats s) => switch (this) {
    firstLesson || tenLessons || fiftyLessons => s.lessons,
    threeDays || week => s.bestStreak,
    firstQuiz => s.quizzes,
    perfectQuiz => s.perfectQuizzes,
    threeTopics => s.topicsStarted,
    firstTopic => s.topicsFinished,
    collector => s.savedFacts,
  }.clamp(0, goal);

  bool earned(ReadingStats s) => progress(s) >= goal;
}
