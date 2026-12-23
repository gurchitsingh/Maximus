// ignore_for_file: avoid_print
// Throwaway: renders the main screens with the real content and prints them.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:maximus/core/widgets/widgets.dart';
import 'package:maximus/features/on_this_day/on_this_day_card.dart';

import 'app_harness.dart';
import 'features/home_structure_test.dart' show TodayOtd;

final _all = {
  for (final f in Directory('../backend/data/titles').listSync())
    if (f.path.endsWith('.json'))
      jsonDecode(File(f.path).readAsStringSync()) as Map<String, dynamic>,
};

class Real extends SyncDevSource {
  @override
  Future<String> catalogueJson() {
    final j = jsonDecode(File('assets/dev/catalogue.json').readAsStringSync())
        as Map<String, dynamic>;
    final base = (j['titles'] as List).first as Map<String, dynamic>;
    j['titles'] = [
      for (final t in _all)
        {
          for (final k in base.keys) k: t[k] ?? base[k],
          'id': t['id'],
          'poster_image_id': null,
          'hero_image_id': null,
          'lesson_count': (t['lessons'] as List).length,
          'quiz_count': (t['quiz'] as List).length,
          'linked_title_ids': <String>[],
        },
    ];
    j['featured_id'] = 'space-history';
    return Future.value(jsonEncode(j));
  }

  @override
  Future<String> titleJson(String id) {
    final base = (jsonDecode(File('assets/dev/catalogue.json').readAsStringSync())
        as Map<String, dynamic>)['titles'][0] as Map<String, dynamic>;
    final t = jsonDecode(
      File('../backend/data/titles/$id.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    t['reading_minutes'] = 36;
    t['lesson_count'] = (t['lessons'] as List).length;
    t['quiz_count'] = (t['quiz'] as List).length;
    t['content_version'] = base['content_version'];
    t['updated_at'] = base['updated_at'];
    for (final k in ['lessons', 'quiz', 'feed_facts', 'images', 'sources']) {
      for (final x in t[k] as List) {
        (x as Map)['title_id'] ??= id;
        if (k == 'lessons') {
          x['reading_minutes'] ??= 3;
          x['body'] ??= '';
          x['image_ids'] ??= <String>[];
          x['source_ids'] ??= <String>[];
        }
      }
    }
    return Future.value(jsonEncode(t));
  }
}


Future<void> _shot(WidgetTester tester, String name) async {
  await tester.runAsync(() async {
    for (var i = 0; i < 2; i++) {
      for (final e in find.byType(Image).evaluate().toList()) {
        await precacheImage((e.widget as Image).image, e, onError: (_, _) {});
      }
      await Future<void>.delayed(const Duration(milliseconds: 150));
    }
  });
  await AppHarness.settle(tester);
  final o = tester.takeException();
  if (o != null) print('SHOTERR $name $o');
  final layer = tester.binding.renderViews.first;
  await tester.runAsync(() async {
    final img = await (layer.debugLayer! as OffsetLayer).toImage(
      Offset.zero & const Size(1080, 2400),
      pixelRatio: 0.4,
    );
    final png = await img.toByteData(format: ui.ImageByteFormat.png);
    final b = base64Encode(png!.buffer.asUint8List());
    for (var i = 0, n = 0; i < b.length; i += 4000, n++) {
      print('SHOT|$name|$n|${b.substring(i, (i + 4000).clamp(0, b.length))}|');
    }
  });
}

void main() {
  testWidgets('screens', (tester) async {
    tester.view.devicePixelRatio = 2.625;
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.padding = const FakeViewPadding(top: 80, bottom: 40);
    addTearDown(tester.view.reset);
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final h = await AppHarness.pump(
      tester,
      contentSource: Real(),
      overrides: [onThisDaySourceProvider.overrideWithValue(TodayOtd())],
    );
    final withFacts = [
      for (final t in _all)
        if ((t['feed_facts'] as List).length > 1) t['id'] as String,
    ];
    print('FACTS $withFacts');
    await AppHarness.run(tester, () async {
      for (final id in ['sikh-history', 'roman-history', 'ancient-greece']) {
        await h.db.userStateDao.addToStudyList(id);
      }
      for (final id in withFacts.take(3)) {
        final t = _all.firstWhere((t) => t['id'] == id);
        for (final f in (t['feed_facts'] as List).take(2)) {
          await h.db.userStateDao.toggleFactSaved(
            factId: (f as Map)['id'] as String,
            titleId: id,
          );
        }
      }
    });
    for (final (id, n) in [
      ('ancient-egypt', 99),
      ('napoleon', 99),
      ('mongol-empire', 99),
      ('ancient-greece', 3),
      ('sikh-history', 1),
    ]) {
      final t = _all.firstWhere((t) => t['id'] == id);
      for (final l in (t['lessons'] as List).take(n)) {
        await AppHarness.run(
          tester,
          () => h.db.userStateDao.completeLesson(
            titleId: id,
            lessonId: (l as Map)['id'] as String,
            lessonIndex: l['index'] as int,
          ),
        );
      }
    }
    await AppHarness.settle(tester);
    final router = GoRouter.of(tester.element(find.byType(Scaffold).first));
    Future<void> go(String path, String name, {double scroll = 0}) async {
      router.go(path);
      await AppHarness.settle(tester);
      if (scroll > 0) {
        await tester.dragFrom(const Offset(200, 700), Offset(0, -scroll));
        await AppHarness.settle(tester);
      }
      await _shot(tester, name);
    }

    await _shot(tester, '01home');
    await go('/library', '02library');
    await go('/library', '02libraryb', scroll: 300);
    await go('/library/list/study', '03study');
    await go('/library/list/facts', '03facts');
    await go('/profile', '04profile');
    router.go('/home');
    await AppHarness.settle(tester);
    router.push('/sheet/ancient-greece');
    await AppHarness.settle(tester);
    await _shot(tester, '05sheet');
    await go('/title/ancient-greece/journey', '06journey');
    await go('/title/ancient-greece/lesson/ancient-greece.l04?page=2', '07reader');
    await tester.tap(find.bySemanticsLabel('Next lesson'));
    await AppHarness.settle(tester);
    await _shot(tester, '08card');
    await tester.tap(find.text('Turn it over'));
    await AppHarness.settle(tester);
    await _shot(tester, '08cardb');
    await tester.tap(find.text('Continue'));
    await AppHarness.settle(tester);
    await _shot(tester, '09welldone');
    await tester.tap(find.text("Let's practise"));
    await AppHarness.settle(tester);
    await _shot(tester, '10quiz');
    await tester.tap(find.byType(AnswerOption).first);
    await AppHarness.settle(tester);
    await _shot(tester, '10quizb');
    await go('/feed', '11feed');
    await go('/explore', '12explore');
    await go('/library/topics', '13topics');
    await go('/settings', '14settings');
    await tester.dragFrom(const Offset(200, 700), const Offset(0, -650));
    await AppHarness.settle(tester);
    await _shot(tester, '14settingsb');
    await go('/title/ancient-greece/chat', '15chat');
    await go('/title/napoleon/journey/quiz/final', '16final');
    await go('/title/ancient-greece/journey/quiz/1', '17q');
    for (var i = 0; i < 5; i++) {
      await tester.tap(find.byType(AnswerOption).last);
      await AppHarness.settle(tester);
      await tester.tap(find.text(i == 4 ? 'See result' : 'Continue'));
      await AppHarness.settle(tester);
    }
    await _shot(tester, '17low');
    await h.dispose(tester);
  }, timeout: const Timeout(Duration(minutes: 6)));

  testWidgets('first launch', (tester) async {
    tester.view.devicePixelRatio = 2.625;
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.padding = const FakeViewPadding(top: 80, bottom: 40);
    addTearDown(tester.view.reset);
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final h = await AppHarness.pump(
      tester,
      contentSource: Real(),
      signedIn: false,
      onboarded: false,
    );
    Future<void> tap(String t) async {
      await tester.ensureVisible(find.text(t));
      await tester.pump();
      await tester.tap(find.text(t));
      await AppHarness.settle(tester);
    }

    await _shot(tester, '20welcome');
    await tap('Get started');
    await _shot(tester, '21story');
    await tap('Continue');
    for (final t in ['Roman history', 'Ancient Greece', 'Sikh history']) {
      await tap(t);
    }
    await _shot(tester, '22topics');
    await tap('Continue with 3');
    await tap('Ashoka');
    await _shot(tester, '23leaders');
    await tap('Continue');
    await tap('2 lessons');
    await _shot(tester, '24goal');
    await tap('Continue');
    await _shot(tester, '25look');
    await tap('Continue');
    await tap('A friend');
    await _shot(tester, '26found');
    await tap('Continue');
    await _shot(tester, '27ready');
    await tap('Continue');
    await _shot(tester, '28signup');
    await h.dispose(tester);
  }, timeout: const Timeout(Duration(minutes: 6)));
}
