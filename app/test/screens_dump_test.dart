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
        if (k == 'lessons') x['reading_minutes'] ??= 3;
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
    for (final (id, n) in [('ancient-greece', 3), ('sikh-history', 1)]) {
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
    await go('/home', '02home', scroll: 600);
    await go('/home', '03home', scroll: 600);
    await go('/explore', '04explore');
    await go('/explore', '05explore', scroll: 420);
    await go('/explore/era/india', '06era');
    await go('/library', '07library');
    await go('/profile', '08profile');
    await go('/profile', '09profile', scroll: 500);
    await go('/feed', '10feed');
    router.go('/home');
    await AppHarness.settle(tester);
    router.push('/sheet/ancient-greece');
    await AppHarness.settle(tester);
    await _shot(tester, '11sheet');
    await go('/title/ancient-greece/journey', '12journey');
    await go('/title/ancient-greece/lesson/ancient-greece.l04', '13reader');
    await go('/title/ancient-greece/journey/quiz/1', '14quiz');
    await tester.tap(find.byType(AnswerOption).first);
    await AppHarness.settle(tester);
    await _shot(tester, '14quizb');
    await go('/title/ancient-greece/chat', '15chat');
    await go('/settings', '16settings');
    await h.dispose(tester);
  }, timeout: const Timeout(Duration(minutes: 6)));
}
