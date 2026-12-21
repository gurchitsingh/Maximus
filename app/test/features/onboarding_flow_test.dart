// Onboarding (FLOW 2): theme and text size, 3 to 5 interests, 1 to 3 leaders,
// first matches, how did you find us. Skippable, picks stored as interests.
// Here the person is signed in (onboarding after "Clear my data"); the
// signed-out first run is in first_run_flow_test.dart.
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/widgets.dart' show Key;
import 'package:flutter_test/flutter_test.dart';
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
    const ob = '/onboarding/theme';
    expect(
      authRedirect(
        '/onboarding/matches',
        signedIn,
        onboardingPath: ob,
        onboardingDone: true,
      ),
      '/home',
    );
    expect(
      authRedirect('/onboarding/matches', signedIn, onboardingPath: ob),
      isNull,
    );
  });

  testWidgets('a first run starts on step 1 of 5 with a progress bar', (
    tester,
  ) async {
    await _firstRun(tester);
    expect(find.text('Step 1 of 5'), findsOneWidget);
    expect(find.text('How do you like to read?'), findsOneWidget);
    expect(find.byType(HomeScreen), findsNothing);
  });

  testWidgets('full flow: picks are stored and seed the first matches', (
    tester,
  ) async {
    final h = await _firstRun(tester);

    // 1 theme and text size: Light, then the slider to Large.
    await _tap(tester, find.text('Light'));
    await tester.drag(
      find.byKey(const Key('onboarding-text-size')),
      const Offset(400, 0),
    );
    await AppHarness.settle(tester);
    expect(find.text('Large'), findsWidgets);
    await _tap(tester, find.text('Continue'));

    // 2 interests: Continue is closed until 3 are picked.
    expect(find.text('Step 2 of 5'), findsOneWidget);
    expect(find.text('What are you into?'), findsOneWidget);
    expect(find.text('Pick 3 more'), findsOneWidget);
    for (final n in ['Ancient Greece', 'Mongol Empire', 'Napoleon']) {
      await _tap(tester, find.text(n));
    }
    expect(find.textContaining('3 picked'), findsOneWidget);
    await _tap(tester, find.text('Continue'));

    // 3 leaders: Continue is closed until one is picked.
    expect(find.text('Step 3 of 5'), findsOneWidget);
    expect(find.text('Pick one leader'), findsOneWidget);
    await _tap(tester, find.text('Julius Caesar'));
    await _tap(tester, find.text('Marcus Aurelius'));
    await _tap(tester, find.text('See my matches'));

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

    // 4 first matches: counted up, led by the picked topics.
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('Step 4 of 5'), findsOneWidget);
    expect(find.text('Your first matches'), findsOneWidget);
    expect(
      find.text('Because you chose Julius Caesar, Marcus Aurelius.'),
      findsOneWidget,
    );
    expect(find.textContaining('%'), findsWidgets);

    // 5 how did you find us, then Home: this person is signed in already.
    await _tap(tester, find.text('Continue'));
    expect(find.text('Step 5 of 5'), findsOneWidget);
    await _tap(tester, find.text('Skip'));
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(
      await AppHarness.run(
        tester,
        () => h.db.settingsDao.read('onboarding_done'),
      ),
      'true',
    );
    final theme = await AppHarness.run(
      tester,
      () => h.db.settingsDao.read('theme'),
    );
    expect(theme, 'light');
  });

  testWidgets('every step can be skipped and nothing is stored', (
    tester,
  ) async {
    final h = await _firstRun(tester);
    for (var i = 1; i <= 3; i++) {
      expect(find.text('Step $i of 5'), findsOneWidget);
      await _tap(tester, find.text('Skip'));
    }
    // No signal yet: no badges, an honest sub line, and still a way on.
    expect(find.text('Step 4 of 5'), findsOneWidget);
    expect(find.text('Here are some good places to start.'), findsOneWidget);
    expect(find.textContaining('%'), findsNothing);
    await _tap(tester, find.text('Continue'));
    expect(find.text('Step 5 of 5'), findsOneWidget);
    await _tap(tester, find.text('Skip'));
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(
      await AppHarness.run(tester, () => h.db.select(h.db.interests).get()),
      isEmpty,
    );
  });

  testWidgets('Back returns to the step before', (tester) async {
    await _firstRun(tester);
    await _tap(tester, find.text('Continue'));
    expect(find.text('Step 2 of 5'), findsOneWidget);
    await _tap(tester, find.bySemanticsLabel('Back'));
    expect(find.text('Step 1 of 5'), findsOneWidget);
    // Signed in, there is no Back on the first step.
    expect(find.bySemanticsLabel('Back'), findsNothing);
  });

  testWidgets('a sixth interest is refused and a pick can be swapped', (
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
    // Switching to regions keeps the picks; dropping one frees a place.
    await _tap(tester, find.text('By region'));
    await _tap(tester, find.text('Renaissance'));
    expect(find.textContaining('4 picked'), findsOneWidget);
    await _tap(tester, find.text('Napoleon'));
    expect(find.textContaining('5 picked'), findsOneWidget);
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
    expect(find.text('Step 1 of 5'), findsNothing);
  });
}
