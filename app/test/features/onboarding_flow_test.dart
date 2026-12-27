// Onboarding: the story, 3 to 5 topics, 2 or 3 leaders, a daily goal, look and
// text size, how did you find us, the first lesson. All but the leaders
// can be skipped.
// Here the person is signed in (onboarding after "Clear my data"); the
// signed-out first run is in first_run_flow_test.dart.
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/widgets.dart' show Key;
import 'package:flutter_test/flutter_test.dart';
import 'package:maximus/core/widgets/widgets.dart';
import 'package:maximus/data/db/app_database.dart';
import 'package:maximus/features/auth/auth_models.dart';
import 'package:maximus/features/auth/auth_redirect.dart';
import 'package:maximus/features/home/home_screen.dart';
import 'package:maximus/features/onboarding/onboarding_data.dart';

import '../app_harness.dart';
import '../fakes/topics_source.dart';
import '../helpers.dart';

Future<AppHarness> _firstRun(WidgetTester tester, {AppDatabase? db}) async {
  usePixel8(tester);
  return AppHarness.pump(
    tester,
    db: db,
    contentSource: TopicsSource(),
    onboarded: false,
  );
}

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.tap(f);
  await AppHarness.settle(tester);
}

Finder _step(int n) => find.bySemanticsLabel('Step $n of 7');

void main() {
  group('leader tags', () {
    test('exactly the 12 leaders, in order, each with a served topic', () {
      expect(
        [for (final l in OnboardingLeaders.all) l.name],
        [
          'Alexander the Great',
          'Julius Caesar',
          'Cleopatra VII',
          'Marcus Aurelius',
          'Genghis Khan',
          'Napoleon',
          'Ashoka',
          'Chhatrapati Shivaji Maharaj',
          'Maharaja Ranjit Singh',
          'Elizabeth I',
          'Guru Gobind Singh Ji',
          'Maharana Pratap',
        ],
      );
      expect(
        {for (final l in OnboardingLeaders.all) l.key}.length,
        12,
        reason: 'keys are unique',
      );
      // The mapped ids are real: each has a title file in the backend data.
      for (final l in OnboardingLeaders.all) {
        expect(
          File('../backend/data/titles/${l.topicId}.json').existsSync(),
          isTrue,
          reason: '${l.name} -> ${l.topicId}',
        );
      }
    });

    test(
      'Marcus Aurelius maps to roman-history; new tags map to their titles',
      () {
        expect(
          OnboardingLeaders.byKey('marcus-aurelius')!.topicId,
          'roman-history',
        );
        expect(
          OnboardingLeaders.byKey('guru-gobind-singh-ji')!.topicId,
          'sikh-history',
        );
        expect(
          OnboardingLeaders.byKey('maharana-pratap')!.topicId,
          'rajput-history',
        );
      },
    );

    test('a stored list keeps the known leaders once, in order', () {
      expect(OnboardingLeaders.parse(null), isEmpty);
      expect(OnboardingLeaders.parse(''), isEmpty);
      expect(OnboardingLeaders.parse('napoleon,nobody,ashoka,napoleon'), [
        'napoleon',
        'ashoka',
      ]);
    });

    test('a topic shared by two leaders is stored once', () {
      expect(OnboardingLeaders.topicIds(['julius-caesar', 'marcus-aurelius']), [
        'roman-history',
      ]);
      expect(OnboardingLeaders.topicIds(['genghis-khan', 'napoleon']), [
        'mongol-empire',
        'napoleon',
      ]);
    });
  });

  test('router: onboarding is left for Home once done', () {
    const signedIn = SignedIn(AuthUser(id: 'u', email: 'a@b.co'));
    const ob = '/onboarding/story';
    expect(
      authRedirect(
        '/onboarding/ready',
        signedIn,
        onboardingPath: ob,
        onboardingDone: true,
      ),
      '/home',
    );
    expect(
      authRedirect('/onboarding/ready', signedIn, onboardingPath: ob),
      isNull,
    );
  });

  testWidgets('a first run starts on step 1 of 7 with a progress bar', (
    tester,
  ) async {
    await _firstRun(tester);
    expect(_step(1), findsOneWidget);
    expect(find.byType(StepBar), findsOneWidget);
    expect(find.textContaining('You pick the topics'), findsOneWidget);
    expect(find.byType(HomeScreen), findsNothing);
  });

  testWidgets('full flow: picks, goal and look are stored', (tester) async {
    final h = await _firstRun(tester);
    await _tap(tester, find.text('Continue'));

    // Topics: Continue is closed until 3 are picked.
    expect(_step(2), findsOneWidget);
    expect(find.textContaining('What are you into?'), findsOneWidget);
    expect(find.text('Pick 3 more'), findsOneWidget);
    for (final n in ['Ancient Greece', 'Mongol Empire', 'Napoleon']) {
      await _tap(tester, find.text(n));
    }
    await _tap(tester, find.text('Continue with 3'));

    // Leaders: no Skip, and Continue is closed until two are picked.
    expect(_step(3), findsOneWidget);
    expect(find.textContaining('Pick 2 or 3.'), findsOneWidget);
    expect(find.text('Skip'), findsNothing);
    expect(find.text('Pick 2 more'), findsOneWidget);
    await _tap(tester, find.text('Julius Caesar'));
    final button = tester.widget<PrimaryButton>(
      find.widgetWithText(PrimaryButton, 'Pick 1 more'),
    );
    expect(button.onPressed, isNull);
    await _tap(tester, find.text('Marcus Aurelius'));
    await _tap(tester, find.text('Continue'));

    // Both Romans seed Roman history once; picks are in the database.
    final rows = await AppHarness.run(
      tester,
      () => h.db.select(h.db.interests).get(),
    );
    expect(
      {for (final r in rows) '${r.kind}:${r.titleId}'},
      {
        'topic_pick:ancient-greece',
        'topic_pick:mongol-empire',
        'topic_pick:napoleon',
        'leader_pick:roman-history',
      },
    );
    expect(rows.every((r) => r.dirty), isTrue, reason: 'queued for sync');

    // Daily goal.
    expect(_step(4), findsOneWidget);
    await _tap(tester, find.text('2 lessons'));
    await _tap(tester, find.text('Continue'));

    // Look and text size: Light, then the slider to Large.
    expect(_step(5), findsOneWidget);
    await _tap(tester, find.text('Light'));
    await tester.drag(
      find.byKey(const Key('onboarding-text-size')),
      const Offset(400, 0),
    );
    await AppHarness.settle(tester);
    await _tap(tester, find.text('Continue'));

    expect(_step(6), findsOneWidget);
    await _tap(tester, find.text('Skip'));

    // The first lesson, then Home: this person is signed in already.
    expect(find.text('Your first lesson of the day'), findsOneWidget);
    await _tap(tester, find.text('Continue'));
    expect(find.byType(HomeScreen), findsOneWidget);
    final s = await AppHarness.run(tester, h.db.settingsDao.readAll);
    expect(s['onboarding_done'], 'true');
    expect(s['theme'], 'light');
    expect(s['text_size'], 'large');
    expect(s['daily_goal'], '2');
    expect(s['picked_leaders'], 'julius-caesar,marcus-aurelius');
  });

  testWidgets('every step but the leaders can be skipped', (tester) async {
    final h = await _firstRun(tester);
    for (var i = 1; i <= 6; i++) {
      expect(_step(i), findsOneWidget);
      if (i == OnboardingStep.leaders.number) {
        await _tap(tester, find.text('Napoleon'));
        await _tap(tester, find.text('Ashoka'));
        await _tap(tester, find.text('Continue'));
      } else {
        await _tap(tester, find.text('Skip'));
      }
    }
    expect(_step(7), findsOneWidget);
    await _tap(tester, find.text('Continue'));
    expect(find.byType(HomeScreen), findsOneWidget);
    final rows = await AppHarness.run(
      tester,
      () => h.db.select(h.db.interests).get(),
    );
    expect(rows.map((r) => r.kind).toSet(), {'leader_pick'});
  });

  testWidgets('Back returns to the step before', (tester) async {
    await _firstRun(tester);
    await _tap(tester, find.text('Continue'));
    expect(_step(2), findsOneWidget);
    await _tap(tester, find.bySemanticsLabel('Back'));
    expect(_step(1), findsOneWidget);
    // Signed in, there is no Back on the first step.
    expect(find.bySemanticsLabel('Back'), findsNothing);
  });

  testWidgets('a sixth topic is refused and a pick can be swapped', (
    tester,
  ) async {
    await _firstRun(tester);
    await _tap(tester, find.text('Continue'));
    for (final n in [
      'Ancient Greece',
      'Roman history',
      'Ancient India',
      'Mongol Empire',
      'Renaissance',
    ]) {
      await _tap(tester, find.text(n));
    }
    await _tap(tester, find.text('Napoleon'));
    expect(find.textContaining('Tap one to swap it out'), findsOneWidget);
    // Dropping one frees a place.
    await _tap(tester, find.text('Renaissance'));
    expect(find.text('Continue with 4'), findsOneWidget);
    await _tap(tester, find.text('Napoleon'));
    expect(find.text('Continue with 5'), findsOneWidget);
  });

  testWidgets('a third leader is the last; a fourth is refused', (
    tester,
  ) async {
    await _firstRun(tester);
    await _tap(tester, find.text('Skip'));
    await _tap(tester, find.text('Skip'));
    for (final n in ['Ashoka', 'Elizabeth I', 'Napoleon', 'Cleopatra VII']) {
      await _tap(tester, find.text(n));
    }
    expect(find.textContaining('That is 3'), findsOneWidget);
  });

  testWidgets('a finished account goes straight to Home on the next start', (
    tester,
  ) async {
    usePixel8(tester);
    final db = AppDatabase(NativeDatabase.memory());
    await AppHarness.pump(tester, db: db, contentSource: TopicsSource());
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(_step(1), findsNothing);
  });
}
