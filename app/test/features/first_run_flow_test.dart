// The first-run order (FLOW 1 and 2, CONTRACTS 14.5 and 19) in the whole
// app: Welcome, onboarding with no account, "How did you find us?", Sign
// up or Sign in, Home. One group per rule.
import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:maximus/app/app.dart';
import 'package:maximus/app/router.dart';
import 'package:maximus/core/widgets/widgets.dart';
import 'package:maximus/data/api/auth_tokens.dart';
import 'package:maximus/data/db/app_database.dart';
import 'package:maximus/data/sync/sync_record.dart';
import 'package:maximus/features/home/home_screen.dart';
import 'package:maximus/features/settings/voices.dart';
import 'package:maximus/features/shared/picked_leaders.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app_harness.dart';
import '../fakes/fake_auth.dart';
import '../fakes/topics_source.dart';
import '../helpers.dart';

const _pass = 'long enough pass';

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.tap(f);
  await AppHarness.settle(tester);
}

Future<void> _type(WidgetTester tester, String hint, String text) async {
  final f = find.widgetWithText(TextField, hint);
  await tester.ensureVisible(f);
  await tester.enterText(f, text);
  await tester.pump();
}

Future<AppHarness> _start(
  WidgetTester tester, {
  AppDatabase? db,
  FakeAuthBackend? backend,
  bool signedIn = false,
  bool onboarded = false,
}) async {
  usePixel8(tester);
  if (onboarded) {
    // Finished, leaders included, so nothing is asked.
    final seeded = db ??= AppDatabase(NativeDatabase.memory());
    await AppHarness.run(
      tester,
      () => seeded.settingsDao.write('picked_leaders', 'napoleon,ashoka'),
    );
  }
  return AppHarness.pump(
    tester,
    db: db,
    backend: backend,
    signedIn: signedIn,
    onboarded: onboarded,
    sync: true,
    contentSource: TopicsSource(),
    overrides: [ttsVoicesProvider.overrideWith((_) async => const [])],
  );
}

/// Kills the app: everything in memory is gone, the database stays.
Future<void> _kill(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await AppHarness.settle(tester);
}

String _path(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(MaximusApp)))
        .read(routerProvider)
        .state
        .uri
        .path;

/// Android Back. False when the app would close.
Future<bool> _back(WidgetTester tester) async {
  var closed = false;
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.platform,
    (call) async {
      if (call.method == 'SystemNavigator.pop') closed = true;
      return null;
    },
  );
  addTearDown(
    () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      null,
    ),
  );
  await tester.binding.handlePopRoute();
  await AppHarness.settle(tester);
  return !closed;
}

Future<void> _pick(WidgetTester tester, List<String> names) async {
  for (final n in names) {
    await _tap(tester, find.text(n));
  }
}

/// Welcome to the end of onboarding, with picks.
Future<void> _onboard(WidgetTester tester, {String? source}) async {
  await _tap(tester, find.text('Get started'));
  await _tap(tester, find.text('Continue')); // the story
  await _pick(tester, ['Ancient Greece', 'Mongol Empire', 'WW2']);
  await _tap(tester, find.text('Continue with 3'));
  await _pick(tester, ['Napoleon', 'Ashoka']);
  await _tap(tester, find.text('Continue'));
  await _tap(tester, find.text('2 lessons'));
  await _tap(tester, find.text('Continue'));
  await _tap(tester, find.text('Light'));
  await _tap(tester, find.text('Continue'));
  expect(find.text('How did you find us?'), findsOneWidget);
  if (source == null) {
    await _tap(tester, find.text('Skip'));
  } else {
    await _tap(tester, find.text(source));
    await _tap(tester, find.text('Continue'));
  }
  expect(find.text('Your first lesson of the day'), findsOneWidget);
  await _tap(tester, find.text('Continue'));
}

/// From the topics to the last step, skipping all but the leaders.
Future<void> _skipToEnd(WidgetTester tester) async {
  await _tap(tester, find.text('Skip'));
  await _pick(tester, ['Napoleon', 'Ashoka']);
  await _tap(tester, find.text('Continue'));
  for (var i = 0; i < 3; i++) {
    await _tap(tester, find.text('Skip'));
  }
}

Future<void> _signUp(WidgetTester tester, String email) async {
  await _type(tester, 'Email', email);
  await _type(tester, 'Password', _pass);
  await _type(tester, 'Confirm password', _pass);
  await _tap(tester, find.text('Create account'));
  await AppHarness.settle(tester);
}

Future<void> _signIn(WidgetTester tester) async {
  await _type(tester, 'Email', AppHarness.email);
  await _type(tester, 'Password', AppHarness.password);
  await _tap(tester, find.text('Sign in'));
  await AppHarness.settle(tester);
}

Set<String> _accountPicks(AppHarness h, String email) => {
  for (final r in h.backend.sync.live(
    h.backend.users[email]!.id,
    SyncKind.interest,
  ))
    r.id,
};

Future<String?> _setting(WidgetTester tester, AppHarness h, String key) =>
    AppHarness.run(tester, () => h.db.settingsDao.read(key));

const _picks = {
  'topic_pick:ancient-greece',
  'topic_pick:mongol-empire',
  'topic_pick:ww2',
  'leader_pick:napoleon',
  'leader_pick:ancient-india',
};

/// Every page the router shows from now on.
Set<String> _seen(WidgetTester tester) {
  final seen = <String>{};
  final router = ProviderScope.containerOf(
    tester.element(find.byType(MaximusApp)),
  ).read(routerProvider);
  void note() => seen.add(router.state.uri.path);
  router.routerDelegate.addListener(note);
  addTearDown(() => router.routerDelegate.removeListener(note));
  return seen;
}

List<String> _leaders(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(MaximusApp)))
        .read(pickedLeaderIdsProvider);

String? _accountLeaders(AppHarness h, String email) =>
    h.backend.sync
            .record(
              h.backend.users[email]!.id,
              SyncKind.setting,
              'picked_leaders',
            )
            ?.data?['value']
        as String?;

/// An account that finished onboarding on another phone. [leaders] null: from
/// before the leaders were synced, with only the [leaderTopics] known.
FakeAuthBackend _veteran({
  bool goal = true,
  String? leaders = 'napoleon,ashoka',
  List<String> leaderTopics = const [],
}) {
  final at = DateTime.utc(2026, 12, 1);
  final b = FakeAuthBackend();
  final u = b.addUser(AppHarness.email, password: AppHarness.password);
  b.sync
    ..put(u.id, SyncKind.setting, 'onboarding_done', {'value': 'true'}, at)
    ..put(u.id, SyncKind.setting, 'theme', {'value': 'dark'}, at)
    ..put(u.id, SyncKind.interest, 'topic_pick:roman-history', {
      'kind': 'topic_pick',
      'title_id': 'roman-history',
      'position': 0,
      'picked_at': zTime(at),
    }, at);
  if (leaders != null) {
    b.sync.put(u.id, SyncKind.setting, 'picked_leaders', {
      'value': leaders,
    }, at);
  }
  for (final (i, t) in leaderTopics.indexed) {
    b.sync.put(u.id, SyncKind.interest, 'leader_pick:$t', {
      'kind': 'leader_pick',
      'title_id': t,
      'position': i,
      'picked_at': zTime(at),
    }, at);
  }
  if (goal) {
    b.sync.put(u.id, SyncKind.setting, 'daily_goal', {'value': '2'}, at);
  }
  return b;
}

void main() {
  group('order', () {
    testWidgets('Welcome, onboarding, source, Sign up, Home; picks land on '
        'the account', (tester) async {
      final h = await _start(tester);
      expect(find.text('Get started'), findsOneWidget);
      expect(find.text('I already have an account'), findsOneWidget);
      // It waits for a choice: no timer moves it on.
      await tester.pump(const Duration(seconds: 5));
      expect(_path(tester), '/');

      await _onboard(tester, source: 'Instagram');
      expect(h.backend.calls, isEmpty, reason: 'no account needed so far');
      expect(find.text('Shall I remember all this for you?'), findsOneWidget);
      expect(find.text('Continue with Google'), findsOneWidget);
      expect(find.text('Sign in'), findsOneWidget);

      await _signUp(tester, 'lin@example.com');
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(_accountPicks(h, 'lin@example.com'), _picks);
      final id = h.backend.users['lin@example.com']!.id;
      expect(
        h.backend.sync.record(id, SyncKind.setting, 'theme')!.data!['value'],
        'light',
      );
    });

    testWidgets('Google sign-up gets the picks too', (tester) async {
      final h = await _start(tester);
      await _onboard(tester);
      await _tap(tester, find.text('Continue with Google'));
      await AppHarness.settle(tester);
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(_accountPicks(h, 'grace@example.com'), _picks);
    });

    testWidgets('no guest mode: Home stays closed after onboarding', (
      tester,
    ) async {
      await _start(tester);
      await _onboard(tester);
      final router = ProviderScope.containerOf(
        tester.element(find.byType(MaximusApp)),
      ).read(routerProvider);
      for (final p in ['/home', '/library', '/title/ww2/chat']) {
        router.go(p);
        await AppHarness.settle(tester);
        expect(_path(tester), '/', reason: p);
      }
      // Finished already: Get started goes on to Sign up.
      await _tap(tester, find.text('Get started'));
      expect(_path(tester), '/sign-up');
    });
  });

  group('closing the app midway loses nothing', () {
    testWidgets('mid-step: back on that step with the taps kept', (
      tester,
    ) async {
      final db = AppDatabase(NativeDatabase.memory());
      await _start(tester, db: db);
      await _tap(tester, find.text('Get started'));
      await _tap(tester, find.text('Continue'));
      await _pick(tester, ['Ancient Greece', 'WW2']);
      await _kill(tester);

      await _start(tester, db: db);
      await _tap(tester, find.text('Get started'));
      expect(find.textContaining('What are you into?'), findsOneWidget);
      expect(find.text('Pick 1 more'), findsOneWidget);
      await _pick(tester, ['Napoleon']);
      await _tap(tester, find.text('Continue with 3'));

      // Both leaders map to Roman history, so the names must be stored.
      await _pick(tester, ['Julius Caesar', 'Marcus Aurelius']);
      await _kill(tester);
      await _start(tester, db: db);
      await _tap(tester, find.text('Get started'));
      expect(find.textContaining('Whose mind interests you?'), findsOneWidget);
      final picked = tester.widgetList<MxPressable>(
        find.byWidgetPredicate((w) => w is MxPressable && w.toggled == true),
      );
      expect(picked.map((w) => w.semanticLabel), [
        'Julius Caesar',
        'Marcus Aurelius',
      ]);
      await _tap(tester, find.text('Continue'));
      expect(find.text('How much a day feels right?'), findsOneWidget);
    });

    testWidgets('before sign-up: Get started goes to Sign up and the picks '
        'still reach the account', (tester) async {
      final db = AppDatabase(NativeDatabase.memory());
      await _start(tester, db: db);
      await _onboard(tester, source: 'A friend');
      await _kill(tester);

      final h = await _start(tester, db: db);
      await _tap(tester, find.text('Get started'));
      expect(_path(tester), '/sign-up');
      await _signUp(tester, 'lin@example.com');
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(_accountPicks(h, 'lin@example.com'), _picks);
    });
  });

  group('I already have an account', () {
    testWidgets('Sign in, then Home, with no onboarding', (tester) async {
      await _start(tester, backend: _veteran());
      await _tap(tester, find.text('I already have an account'));
      expect(find.text('Welcome back'), findsOneWidget);
      await _signIn(tester);
      expect(find.byType(HomeScreen), findsOneWidget);
    });

    testWidgets("the account's picks and theme win over local ones", (
      tester,
    ) async {
      final h = await _start(tester, backend: _veteran());
      await _onboard(tester);
      await _tap(tester, find.text('Sign in'));
      await _signIn(tester);
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(_accountPicks(h, AppHarness.email), {'topic_pick:roman-history'});
      final local = await AppHarness.run(
        tester,
        () => h.db.select(h.db.interests).get(),
      );
      expect(local.map((r) => r.titleId), ['roman-history']);
      expect(await _setting(tester, h, 'theme'), 'dark');
    });
  });

  group('fewer than 2 known leaders', () {
    const step = '/onboarding/leaders';

    Future<AppHarness> signIn(WidgetTester tester, FakeAuthBackend b) async {
      final h = await _start(tester, backend: b);
      await _tap(tester, find.text('I already have an account'));
      await _signIn(tester);
      await AppHarness.settle(tester);
      return h;
    }

    testWidgets('only the leaders step, once, then Home', (tester) async {
      final db = AppDatabase(NativeDatabase.memory());
      final backend = _veteran(leaders: null, leaderTopics: ['roman-history']);
      final h = await _start(tester, db: db, backend: backend);
      final seen = _seen(tester);
      await _tap(tester, find.text('I already have an account'));
      await _signIn(tester);
      await AppHarness.settle(tester);
      expect(_path(tester), step);
      expect(find.text('Skip'), findsNothing);
      expect(find.byType(StepBar), findsNothing);
      expect(find.bySemanticsLabel('Back'), findsNothing);

      // Two taps are not Continue: a third leader can still be added.
      await _pick(tester, ['Julius Caesar', 'Marcus Aurelius']);
      await tester.pump(const Duration(seconds: 6)); // a sync in between
      await AppHarness.settle(tester);
      expect(_path(tester), step);
      await _tap(tester, find.text('Continue'));
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(seen.where((p) => p.startsWith('/onboarding')), {step});
      expect(_leaders(tester), ['julius-caesar', 'marcus-aurelius']);
      expect(await _setting(tester, h, 'onboarding_done'), 'true');
      await tester.pump(const Duration(seconds: 6));
      await AppHarness.settle(tester);
      expect(
        _accountLeaders(h, AppHarness.email),
        'julius-caesar,marcus-aurelius',
      );
      await _kill(tester);

      await _start(tester, db: db, backend: backend, signedIn: true);
      await AppHarness.settle(tester);
      expect(find.byType(HomeScreen), findsOneWidget);
    });

    testWidgets('other pages lead back to the step until it is done', (
      tester,
    ) async {
      await signIn(tester, _veteran(leaders: null));
      final router = ProviderScope.containerOf(
        tester.element(find.byType(MaximusApp)),
      ).read(routerProvider);
      for (final p in ['/home', '/onboarding/interests', '/library']) {
        router.go(p);
        await AppHarness.settle(tester);
        expect(_path(tester), step, reason: p);
      }
      expect(await _back(tester), isFalse);
    });

    testWidgets('a new phone gets the exact leaders and is not asked', (
      tester,
    ) async {
      await _start(
        tester,
        backend: _veteran(
          leaders: 'marcus-aurelius,julius-caesar',
          leaderTopics: ['roman-history'],
        ),
      );
      final seen = _seen(tester);
      await _tap(tester, find.text('I already have an account'));
      await _signIn(tester);
      await AppHarness.settle(tester);
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(seen.where((p) => p.startsWith('/onboarding')), isEmpty);
      expect(_leaders(tester), ['marcus-aurelius', 'julius-caesar']);
    });

    testWidgets('two leader topics from an older app are enough', (
      tester,
    ) async {
      await signIn(
        tester,
        _veteran(leaders: null, leaderTopics: ['napoleon', 'ancient-egypt']),
      );
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(_leaders(tester), ['napoleon', 'cleopatra-vii']);
    });

    testWidgets('leaders tapped on this phone in an older app are sent up, '
        'not asked for', (tester) async {
      final db = AppDatabase(NativeDatabase.memory());
      await AppHarness.run(
        tester,
        () => db.settingsDao.write(
          'onboarding_leaders',
          'julius-caesar,marcus-aurelius',
        ),
      );
      final h = await _start(
        tester,
        db: db,
        backend: _veteran(leaders: null, leaderTopics: ['roman-history']),
        signedIn: true,
      );
      final seen = _seen(tester);
      await tester.pump(const Duration(seconds: 6));
      await AppHarness.settle(tester);
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(seen.where((p) => p.startsWith('/onboarding')), isEmpty);
      expect(
        _accountLeaders(h, AppHarness.email),
        'julius-caesar,marcus-aurelius',
      );
    });

    testWidgets('nothing is asked until the first sync has worked', (
      tester,
    ) async {
      final backend = _veteran(leaders: null)..sync.failPulls = true;
      await signIn(tester, backend);
      expect(find.byType(HomeScreen), findsOneWidget);
      backend.sync.failPulls = false;
      await tester.pump(const Duration(seconds: 31)); // retry
      await AppHarness.settle(tester);
      expect(_path(tester), step);
    });
  });

  group('onboarding is shown once', () {
    testWidgets('an account from before the daily goal sees the new first '
        'launch, once', (tester) async {
      final h = await _start(
        tester,
        backend: _veteran(goal: false, leaders: null),
      );
      await _tap(tester, find.text('I already have an account'));
      await _signIn(tester);
      await AppHarness.settle(tester);
      expect(_path(tester), '/onboarding/story');
      await _tap(tester, find.text('Continue'));
      await _skipToEnd(tester);
      await _tap(tester, find.text('Continue'));
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(await _setting(tester, h, 'daily_goal'), '1');
      // Skipping kept the topics the account already had.
      await tester.pump(const Duration(seconds: 6)); // the next sync
      await AppHarness.settle(tester);
      expect(_accountPicks(h, AppHarness.email), {
        'topic_pick:roman-history',
        'leader_pick:napoleon',
        'leader_pick:ancient-india',
      });
    });

    testWidgets('a finished account never sees it while the first sync '
        'fails', (tester) async {
      final backend = _veteran()..sync.failPulls = true;
      await _start(tester, backend: backend);
      final seen = <String>{};
      final router = ProviderScope.containerOf(
        tester.element(find.byType(MaximusApp)),
      ).read(routerProvider);
      void note() => seen.add(router.state.uri.path);
      router.routerDelegate.addListener(note);
      addTearDown(() => router.routerDelegate.removeListener(note));

      await _tap(tester, find.text('I already have an account'));
      await _signIn(tester);
      expect(find.byType(HomeScreen), findsOneWidget);
      backend.sync.failPulls = false;
      await tester.pump(const Duration(seconds: 31)); // retry
      await AppHarness.settle(tester);
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(seen.where((p) => p.startsWith('/onboarding')), isEmpty);
    });

    testWidgets('signing out goes to Welcome, never through onboarding', (
      tester,
    ) async {
      final h = await _start(tester, signedIn: true, onboarded: true);
      final seen = <String>[];
      final router = ProviderScope.containerOf(
        tester.element(find.byType(MaximusApp)),
      ).read(routerProvider);
      void note() => seen.add(router.state.uri.path);
      router.routerDelegate.addListener(note);
      addTearDown(() => router.routerDelegate.removeListener(note));

      await _tap(tester, find.bySemanticsLabel('Profile'));
      await _tap(tester, find.bySemanticsLabel('Settings'));
      await _tap(tester, find.text('Sign out'));
      await _tap(tester, find.widgetWithText(PrimaryButton, 'Sign out'));
      expect(h.store.values, isNot(contains(TokenKeys.refreshToken)));
      expect(_path(tester), '/');
      expect(find.text('Get started'), findsOneWidget);
      expect(seen.where((p) => p.startsWith('/onboarding')), isEmpty);
    });

    testWidgets('signing out clears the picks for the next person', (
      tester,
    ) async {
      await _start(tester);
      await _onboard(tester);
      await _signUp(tester, 'lin@example.com');
      await _tap(tester, find.bySemanticsLabel('Profile'));
      await _tap(tester, find.bySemanticsLabel('Settings'));
      await _tap(tester, find.text('Sign out'));
      await _tap(tester, find.widgetWithText(PrimaryButton, 'Sign out'));
      await _tap(tester, find.text('Get started'));
      expect(find.bySemanticsLabel('Step 1 of 7'), findsOneWidget);
      await _tap(tester, find.text('Continue'));
      expect(find.text('Pick 3 more'), findsOneWidget);
    });

    testWidgets('signing up without onboarding asks for it, then Home', (
      tester,
    ) async {
      await _start(tester);
      await _tap(tester, find.text('I already have an account'));
      await _tap(tester, find.text('Create an account'));
      await _signUp(tester, 'lin@example.com');
      expect(find.bySemanticsLabel('Step 1 of 7'), findsOneWidget);
      await _tap(tester, find.text('Skip'));
      await _skipToEnd(tester);
      await _tap(tester, find.text('Continue'));
      expect(find.byType(HomeScreen), findsOneWidget);
    });
  });

  group('Android Back', () {
    testWidgets('walks back one step at a time from Sign up to Welcome, '
        'which closes the app', (tester) async {
      await _start(tester);
      await _onboard(tester, source: 'YouTube');
      for (final p in [
        '/onboarding/ready',
        '/onboarding/source',
        '/onboarding/theme',
        '/onboarding/goal',
        '/onboarding/leaders',
        '/onboarding/interests',
        '/onboarding/story',
        '/',
      ]) {
        expect(await _back(tester), isTrue, reason: p);
        expect(_path(tester), p);
      }
      expect(await _back(tester), isFalse);
    });

    testWidgets('Sign in goes to Welcome, Forgot password to Sign in', (
      tester,
    ) async {
      await _start(tester);
      await _tap(tester, find.text('I already have an account'));
      await _tap(tester, find.text('Forgot password?'));
      expect(await _back(tester), isTrue);
      expect(find.text('Welcome back'), findsOneWidget);
      expect(await _back(tester), isTrue);
      expect(_path(tester), '/');
    });

    testWidgets('Home after sign-up never goes back into the flow', (
      tester,
    ) async {
      await _start(tester);
      await _onboard(tester);
      await _signUp(tester, 'lin@example.com');
      expect(await _back(tester), isFalse);
    });
  });

  group('How did you find us?', () {
    testWidgets('five choices, stored on the device, sent after sign-up', (
      tester,
    ) async {
      final db = AppDatabase(NativeDatabase.memory());
      final h = await _start(tester, db: db);
      await _onboard(tester);
      expect(await _setting(tester, h, 'found_us'), isNull, reason: 'skipped');
      await _back(tester);
      await _back(tester);
      expect(find.bySemanticsLabel('Step 6 of 7'), findsOneWidget);
      for (final s in ['A friend', 'Instagram', 'YouTube', 'Somewhere else']) {
        expect(find.text(s), findsOneWidget);
      }
      await _tap(tester, find.text('A friend'));
      await _tap(tester, find.text('Play Store'));
      expect(await _setting(tester, h, 'found_us'), 'play_store');
      await _tap(tester, find.text('Continue'));
      await _tap(tester, find.text('Continue'));
      await _signUp(tester, 'lin@example.com');
      expect(await _setting(tester, h, 'found_us'), 'play_store');
      final sent = h.backend.sync.pushes.expand((p) => p).map((r) => r['id']);
      expect(sent, contains('found_us'));
    });
  });
}
