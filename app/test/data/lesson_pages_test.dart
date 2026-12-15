// v2 lesson shape (docs/LESSON_FORMAT.md 2.2, 2.3, 3): pages, blocks, name
// chips, page images, source ids, quiz fields. Old payloads keep parsing.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:maximus/data/models/title.dart';
import 'package:maximus/features/reader/lesson_page.dart';

import '../fakes/v2_content.dart';

void main() {
  test('parses a v2 title: format, 2 pages, blocks, images, sources', () {
    final d = TitleDetail.fromJson(v2RomanHistory());
    expect(d.lessonFormat, 2);
    final l = d.lessons.first;
    expect(l.paged, isTrue);
    expect(l.pages.map((p) => p.n), [1, 2]);

    final p1 = l.pages.first;
    expect(p1.role, 'before_and_cause');
    expect(p1.paragraphs, [v2P1Para1, v2P1Para2]);
    expect(p1.blocks.single.isContext, isTrue);
    expect(p1.blocks.single.label, 'Behind the story');
    expect(p1.blocks.single.sourceIds, ['roman-history.s01']);
    expect(p1.image!.id, 'roman-history.i02');
    expect(p1.image!.sceneBrief, startsWith('Shepherds'));
    expect(p1.sourceIds, ['roman-history.s01']);

    final p2 = l.pages.last;
    expect(p2.blocks.single.isKey, isTrue);
    expect(p2.blocks.single.label, 'Key point');
    // A brief whose file is not served yet resolves to no image.
    expect(pageImage(d, p2), isNull);
    expect(pageImage(d, p1)!.id, 'roman-history.i02');
  });

  test('wire page: image_id string, name chips, unknown block type', () {
    final p = LessonPage.fromJson({
      'n': 2,
      'role': 'event_and_result',
      'body': 'One.\n\n  \n\nTwo.',
      'blocks': [
        {'type': 'mystery', 'text': 'x', 'source_ids': <String>[]},
      ],
      'names': [
        {
          'name': 'Hannibal',
          'tag': 'Carthaginian general',
          'source_ids': ['s'],
        },
      ],
      'image_id': 'roman-history.i09',
      'source_ids': ['s'],
      'also_new': true,
    });
    expect(p.paragraphs, ['One.', 'Two.']);
    expect(p.blocks.single.label, isNull);
    expect(p.names.single.tag, 'Carthaginian general');
    expect(p.image!.id, 'roman-history.i09');
  });

  test('pages are sorted by n; a missing image is null', () {
    final pages = LessonPage.listFromJson([
      {'n': 2, 'body': 'b'},
      {'n': 1, 'body': 'a', 'image': null},
    ]);
    expect(pages.map((p) => p.body), ['a', 'b']);
    expect(pages.first.image, isNull);
  });

  test('old single-body lessons parse with no pages', () {
    final j = jsonDecode(
      File('assets/dev/chanakya.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    j.remove('lesson_format');
    for (final l in (j['lessons'] as List).cast<Map<String, dynamic>>()) {
      l.remove('pages');
    }
    final d = TitleDetail.fromJson(j);
    expect(d.lessonFormat, 1);
    expect(d.lessons.every((l) => !l.paged), isTrue);
  });

  test('quiz question v2 fields', () {
    final q = QuizQuestion.fromJson({
      'id': 'q1',
      'title_id': 't',
      'lesson_id': 't.l01',
      'prompt': 'p',
      'options': ['a', 'b'],
      'correct_index': 0,
      'explanation': 'e',
      'difficulty': 'easy',
      'status': 'draft',
      'quiz_set': 'mini',
      'page': 2,
      'quote': 'drove out their last king',
    });
    expect(q.quizSet, 'mini');
    expect(q.page, 2);
    expect(q.quote, 'drove out their last king');
  });

  test('read aloud speaks page text, then its block, page by page', () {
    final l = TitleDetail.fromJson(v2RomanHistory()).lessons.first;
    final s = pagedSpeech(l);
    final order = [
      l.heading,
      v2P1Para1,
      v2P1Para2,
      'Behind the story. $v2Context',
      v2P2Para,
      'Key point. $v2Key',
    ].map(s.indexOf).toList();
    expect(order.every((i) => i >= 0), isTrue, reason: s);
    expect([...order]..sort(), order);
  });
}
