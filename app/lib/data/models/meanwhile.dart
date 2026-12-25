// Meanwhile in the world (docs/LEADERS_CONTRACT.md): what happened in
// different places in the same year.
import 'package:meta/meta.dart';

import 'leader.dart' show Json, LessonRef;

@immutable
class MeanwhilePlace {
  const MeanwhilePlace({
    required this.place,
    required this.text,
    required this.image,
    required this.lesson,
  });

  factory MeanwhilePlace.fromJson(Json j) => MeanwhilePlace(
    place: j['place'] as String,
    text: j['text'] as String,
    image: j['image'] as String,
    lesson: LessonRef.maybe(j['lesson']),
  );

  final String place;
  final String text;

  /// A StoryImage reference.
  final String image;
  final LessonRef? lesson;
}

@immutable
class MeanwhileYear {
  const MeanwhileYear(this.year, this.places);

  factory MeanwhileYear.fromJson(Json j) => MeanwhileYear(j['year'] as int, [
    for (final p in j['places'] as List) MeanwhilePlace.fromJson(p as Json),
  ]);

  static List<MeanwhileYear> listFromJson(Json j) => [
    for (final y in j['years'] as List) MeanwhileYear.fromJson(y as Json),
  ];

  /// Negative for BCE.
  final int year;
  final List<MeanwhilePlace> places;
}
