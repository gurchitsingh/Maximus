// go_router config (CONTRACTS 8.3, 19). S6 adds the title sheet, the reader
// and the topic shell; S7 adds the quiz; the chat is features/chat.
// S18 adds Welcome, the sign-in routes and the auth redirect. First run:
// Welcome, onboarding (no account), Sign up, Home.
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/gallery/gallery_screen.dart';
import '../core/theme/tokens.dart';
import '../core/widgets/mx_bottom_sheet.dart';
import '../data/db/tables/user_tables.dart' show SettingKeys;
import '../data/providers.dart' show settingsMapProvider;
import '../data/sync/sync_providers.dart';
import '../features/auth/auth_controller.dart';
import '../features/auth/auth_models.dart';
import '../features/auth/auth_redirect.dart';
import '../features/auth/forgot_password_screen.dart';
import '../features/auth/sign_in_screen.dart';
import '../features/auth/welcome_screen.dart';
import '../features/chat/chat_screen.dart';
import '../features/credits/credits_screen.dart';
import '../features/explore/era_screen.dart';
import '../features/explore/explore_screen.dart';
import '../features/feed/feed_screen.dart';
import '../features/home/home_screen.dart';
import '../features/journey/journey_screen.dart';
import '../features/leader_chat/leader_chat_screen.dart';
import '../features/leader_problems/leader_match_screen.dart';
import '../features/leader_problems/leader_pair_screen.dart';
import '../features/leader_problems/leader_problems_screen.dart';
import '../features/leaders/chapter_screen.dart';
import '../features/leaders/leader_screen.dart';
import '../features/leaders/leaders_screen.dart';
import '../features/library/library_lists.dart';
import '../features/library/library_screen.dart';
import '../features/library/my_topics.dart';
import '../features/meanwhile/meanwhile_screen.dart';
import '../features/onboarding/onboarding_controller.dart';
import '../features/onboarding/onboarding_data.dart';
import '../features/onboarding/onboarding_screens.dart';
import '../features/playbook/playbook_screen.dart';
import '../features/profile/profile_screen.dart';
import '../features/quiz/quiz_result_screen.dart';
import '../features/quiz/quiz_screen.dart';
import '../features/reader/reader_screen.dart';
import '../features/recall/recall_screen.dart';
import '../features/settings/settings_screen.dart';
import '../features/title_sheet/title_sheet.dart';
import '../features/topic/topic_shell.dart';
import '../features/weekly/weekly_screen.dart';
import 'shell.dart';

enum AppRoute {
  splash('/'),
  signIn('/sign-in'),
  signUp('/sign-up'),
  forgotPassword('/forgot-password'),
  onboardingStory('/onboarding/story'),
  onboardingInterests('/onboarding/interests'),
  onboardingLeaders('/onboarding/leaders'),
  onboardingGoal('/onboarding/goal'),
  onboardingTheme('/onboarding/theme'),
  onboardingSource('/onboarding/source'),
  onboardingReady('/onboarding/ready'),
  home('/home'),
  explore('/explore'),
  era('/explore/era/:group'),
  feed('/feed'),
  library('/library'),
  libraryList('/library/list/:list'),
  myTopics('/library/topics'),
  profile('/profile'),
  settings('/settings'),
  titleSheet('/sheet/:titleId'),
  reader('/title/:titleId/lesson/:lessonId'),
  journey('/title/:titleId/journey'),
  journeyQuiz('/title/:titleId/journey/quiz/:quiz'),
  chat('/title/:titleId/chat'),
  quiz('/title/:titleId/quiz'),
  quizResult('/title/:titleId/quiz/result'),
  leaders('/leaders'),
  leader('/leaders/:leaderId'),
  leaderChapter('/leaders/:leaderId/chapter/:chapterId'),
  leaderChat('/leaders/:leaderId/chat'),
  leaderProblems('/leader-problems'),
  leaderMatch('/leader-problems/:problemId'),
  leaderPair('/leader-pairs/:pairId'),
  playbook('/playbook'),
  weeklyTest('/weekly-test'),
  recall('/recall'),
  meanwhile('/meanwhile'),
  credits('/settings/credits'),
  gallery('/dev/gallery');

  const AppRoute(this.path);
  final String path;

  /// The path with `:name` segments filled in (URI-encoded).
  String location([Map<String, String> params = const {}]) =>
      path.replaceAllMapped(
        RegExp(r':(\w+)'),
        (m) => Uri.encodeComponent(
          params[m.group(1)] ??
              (throw ArgumentError(
                'missing route param ${m.group(1)} for $name',
              )),
        ),
      );
}

/// Debug-only start route by name, e.g.
/// `flutter run --dart-define=MX_START=gallery`. A name, not a path, because
/// Git Bash rewrites '/dev/...' arguments into Windows paths.
const _startOverride = String.fromEnvironment('MX_START');

String? _startPath() {
  if (!kDebugMode || _startOverride.isEmpty) return null;
  for (final r in AppRoute.values) {
    if (r.name == _startOverride) return r.path;
  }
  return null;
}

/// Lesson pages fade into each other (previous/next swap in place).
Page<void> _fadePage(GoRouterState state, Widget child) => CustomTransitionPage(
  key: state.pageKey,
  child: child,
  transitionDuration: MxMotion.fade,
  reverseTransitionDuration: MxMotion.fade,
  transitionsBuilder: (_, a, _, c) => FadeTransition(opacity: a, child: c),
);

/// A page that opens over another: it rises a little while it fades in, and
/// sinks away on Back.
Page<void> _risePage(GoRouterState state, Widget child) => CustomTransitionPage(
  key: state.pageKey,
  child: child,
  transitionDuration: MxMotion.pageIn,
  reverseTransitionDuration: MxMotion.fade,
  transitionsBuilder: (context, a, _, c) => FadeTransition(
    opacity: a,
    child: MxMotion.reduced(context)
        ? c
        : SlideTransition(
            position: Tween(
              begin: const Offset(0, 0.06),
              end: Offset.zero,
            ).chain(CurveTween(curve: Curves.easeOutCubic)).animate(a),
            child: c,
          ),
  ),
);

/// Screens reached with `go` have nothing under them, so Android Back would
/// close the app. This sends Back to [to]; null keeps the default.
Widget _backTo(String? Function(WidgetRef ref) to, Widget child) => Consumer(
  builder: (context, ref, _) {
    final path = to(ref);
    return PopScope(
      canPop: path == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && path != null) context.go(path);
      },
      child: child,
    );
  },
);

/// Back from the first onboarding step: Welcome when signed out. Signed in
/// (after "Clear my data") Welcome only redirects here, so close the app.
String? _beforeOnboarding(WidgetRef ref) =>
    ref.watch(authControllerProvider) is SignedOut
    ? AppRoute.splash.path
    : null;

/// Back from Sign up: the last onboarding step once onboarding is finished,
/// else Sign in (the way in without onboarding).
String _beforeSignUp(WidgetRef ref) =>
    ref.watch(settingsMapProvider).value?[SettingKeys.onboardingDone] == 'true'
    ? AppRoute.onboardingReady.path
    : AppRoute.signIn.path;

/// [auth] reads the session for the redirect (CONTRACTS 19) and
/// [refreshListenable] re-runs it on changes. Without [auth] the router
/// behaves as signed in (widget tests that build their own router).
GoRouter buildRouter({
  String? initialLocation,
  AuthState Function()? auth,
  bool Function()? onboardingDone,
  String Function()? onboardingPath,
  bool Function()? leadersOnly,
  Listenable? refreshListenable,
}) {
  // One key per router, so a second app instance (tests) never shares it.
  final rootKey = GlobalKey<NavigatorState>(debugLabel: 'root');
  return GoRouter(
    navigatorKey: rootKey,
    initialLocation: initialLocation ?? _startPath() ?? AppRoute.splash.path,
    refreshListenable: refreshListenable,
    redirect: (context, state) {
      final path = state.uri.path;
      // The Study tab is gone: it is the first section of Library (D40).
      if (path == '/study') return AppRoute.library.path;
      // The gallery is hidden in release and profile builds.
      if (!kDebugMode && path.startsWith('/dev')) return AppRoute.home.path;
      if (auth == null) {
        return path == AppRoute.splash.path ? AppRoute.home.path : null;
      }
      // A finished account that owes its leaders: that one step, then Home.
      if (auth() is SignedIn && (leadersOnly?.call() ?? false)) {
        final leaders = OnboardingStep.leaders.path;
        return path == leaders ? null : leaders;
      }
      return authRedirect(
        path,
        auth(),
        onboardingPath: onboardingPath?.call() ?? OnboardingStep.story.path,
        onboardingDone: onboardingDone?.call() ?? false,
      );
    },
    routes: [
      GoRoute(
        path: AppRoute.splash.path,
        name: AppRoute.splash.name,
        pageBuilder: (_, state) => _fadePage(state, const WelcomeScreen()),
      ),
      for (final (route, back, screen) in [
        (
          AppRoute.signIn,
          (WidgetRef _) => AppRoute.splash.path,
          const SignInScreen(),
        ),
        (
          AppRoute.signUp,
          _beforeSignUp,
          const SignInScreen(mode: AuthMode.signUp),
        ),
      ])
        GoRoute(
          path: route.path,
          name: route.name,
          pageBuilder: (_, state) => _fadePage(state, _backTo(back, screen)),
        ),
      GoRoute(
        path: AppRoute.forgotPassword.path,
        name: AppRoute.forgotPassword.name,
        builder: (_, _) => const ForgotPasswordScreen(),
      ),
      for (final (route, step, screen) in [
        (
          AppRoute.onboardingStory,
          OnboardingStep.story,
          const OnboardingStoryScreen(),
        ),
        (
          AppRoute.onboardingInterests,
          OnboardingStep.interests,
          const OnboardingInterestsScreen(),
        ),
        (
          AppRoute.onboardingLeaders,
          OnboardingStep.leaders,
          const OnboardingLeadersScreen(),
        ),
        (
          AppRoute.onboardingGoal,
          OnboardingStep.goal,
          const OnboardingGoalScreen(),
        ),
        (
          AppRoute.onboardingTheme,
          OnboardingStep.theme,
          const OnboardingThemeScreen(),
        ),
        (
          AppRoute.onboardingSource,
          OnboardingStep.source,
          const OnboardingSourceScreen(),
        ),
        (
          AppRoute.onboardingReady,
          OnboardingStep.ready,
          const OnboardingReadyScreen(),
        ),
      ])
        GoRoute(
          path: route.path,
          name: route.name,
          pageBuilder: (_, state) => _fadePage(
            state,
            _backTo(
              (ref) => ref.watch(leadersOnlyProvider)
                  ? null
                  : step.previous?.path ?? _beforeOnboarding(ref),
              screen,
            ),
          ),
        ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => MainShell(shell: shell),
        branches: [
          for (final (route, screen) in [
            (AppRoute.home, const HomeScreen()),
            (AppRoute.explore, const ExploreScreen()),
            (AppRoute.feed, const FeedScreen()),
            (AppRoute.library, const LibraryScreen()),
            (AppRoute.profile, const ProfileScreen()),
          ])
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: route.path,
                  name: route.name,
                  builder: (_, _) => screen,
                ),
              ],
            ),
        ],
      ),
      GoRoute(
        path: AppRoute.titleSheet.path,
        name: AppRoute.titleSheet.name,
        parentNavigatorKey: rootKey,
        pageBuilder: (_, state) {
          final id = state.pathParameters['titleId']!;
          return MxSheetPage<void>(
            key: state.pageKey,
            builder: (_) => TitleSheet(titleId: id),
          );
        },
      ),
      ShellRoute(
        parentNavigatorKey: rootKey,
        builder: (_, _, child) => TopicShell(child: child),
        routes: [
          GoRoute(
            path: AppRoute.reader.path,
            name: AppRoute.reader.name,
            pageBuilder: (_, state) => _fadePage(
              state,
              ReaderScreen(
                key: ValueKey(state.pathParameters['lessonId']),
                titleId: state.pathParameters['titleId']!,
                lessonId: state.pathParameters['lessonId']!,
                page: int.tryParse(state.uri.queryParameters['page'] ?? ''),
              ),
            ),
          ),
          GoRoute(
            path: AppRoute.journey.path,
            name: AppRoute.journey.name,
            pageBuilder: (_, state) => _risePage(
              state,
              JourneyScreen(titleId: state.pathParameters['titleId']!),
            ),
          ),
          GoRoute(
            path: AppRoute.journeyQuiz.path,
            name: AppRoute.journeyQuiz.name,
            pageBuilder: (_, state) => _risePage(
              state,
              QuizScreen(
                key: ValueKey('quiz:${state.pathParameters['quiz']}'),
                titleId: state.pathParameters['titleId']!,
                quiz: state.pathParameters['quiz']!,
              ),
            ),
          ),
          GoRoute(
            path: AppRoute.chat.path,
            name: AppRoute.chat.name,
            pageBuilder: (_, state) => _risePage(
              state,
              ChatScreen(titleId: state.pathParameters['titleId']!),
            ),
          ),
          GoRoute(
            path: AppRoute.quiz.path,
            name: AppRoute.quiz.name,
            pageBuilder: (_, state) => _risePage(
              state,
              QuizScreen(titleId: state.pathParameters['titleId']!),
            ),
          ),
          GoRoute(
            path: AppRoute.quizResult.path,
            name: AppRoute.quizResult.name,
            pageBuilder: (_, state) => _risePage(
              state,
              QuizResultScreen(
                titleId: state.pathParameters['titleId']!,
                attemptId: int.tryParse(
                  state.uri.queryParameters['attempt'] ?? '',
                ),
              ),
            ),
          ),
        ],
      ),
      GoRoute(
        path: AppRoute.era.path,
        name: AppRoute.era.name,
        parentNavigatorKey: rootKey,
        builder: (_, state) =>
            EraScreen(groupKey: state.pathParameters['group']!),
      ),
      GoRoute(
        path: AppRoute.libraryList.path,
        name: AppRoute.libraryList.name,
        parentNavigatorKey: rootKey,
        builder: (_, state) => LibraryListScreen(
          kind:
              LibraryList.values.asNameMap()[state.pathParameters['list']] ??
              LibraryList.study,
        ),
      ),
      GoRoute(
        path: AppRoute.myTopics.path,
        name: AppRoute.myTopics.name,
        parentNavigatorKey: rootKey,
        builder: (_, _) => const MyTopicsScreen(),
      ),
      // Learn from a Leader and the other new pages (docs/LEADERS_CONTRACT.md).
      for (final (route, screen) in <(AppRoute, Widget Function(GoRouterState))>[
        (AppRoute.leaders, (_) => const LeadersScreen()),
        (
          AppRoute.leader,
          (s) => LeaderScreen(leaderId: s.pathParameters['leaderId']!),
        ),
        (
          AppRoute.leaderChapter,
          (s) => ChapterScreen(
            key: ValueKey(s.uri.path),
            leaderId: s.pathParameters['leaderId']!,
            chapterId: s.pathParameters['chapterId']!,
          ),
        ),
        (
          AppRoute.leaderChat,
          (s) => LeaderChatScreen(leaderId: s.pathParameters['leaderId']!),
        ),
        (AppRoute.leaderProblems, (_) => const LeaderProblemsScreen()),
        (
          AppRoute.leaderMatch,
          (s) => LeaderMatchScreen(problemId: s.pathParameters['problemId']!),
        ),
        (
          AppRoute.leaderPair,
          (s) => LeaderPairScreen(pairId: s.pathParameters['pairId']!),
        ),
        (AppRoute.playbook, (_) => const PlaybookScreen()),
        (AppRoute.weeklyTest, (_) => const WeeklyScreen()),
        (AppRoute.recall, (_) => const RecallScreen()),
        (AppRoute.meanwhile, (_) => const MeanwhileScreen()),
      ])
        GoRoute(
          path: route.path,
          name: route.name,
          parentNavigatorKey: rootKey,
          pageBuilder: (_, state) => _risePage(state, screen(state)),
        ),
      GoRoute(
        path: AppRoute.settings.path,
        name: AppRoute.settings.name,
        parentNavigatorKey: rootKey,
        builder: (_, _) => const SettingsScreen(),
      ),
      GoRoute(
        path: AppRoute.credits.path,
        name: AppRoute.credits.name,
        parentNavigatorKey: rootKey,
        builder: (_, _) => const CreditsScreen(),
      ),
      GoRoute(
        path: AppRoute.gallery.path,
        name: AppRoute.gallery.name,
        parentNavigatorKey: rootKey,
        builder: (_, _) => const GalleryScreen(),
      ),
    ],
  );
}

final routerProvider = Provider<GoRouter>((ref) {
  // Bumped when the kind of session changes, so the redirect runs again.
  // Not on user-detail updates (GET /v1/me): a refresh re-parses the
  // location and the tab shell can restore the wrong branch.
  final refresh = ValueNotifier<int>(0);
  ref.listen(
    authControllerProvider.select(
      (s) => switch (s) {
        AuthLoading() => 0,
        SignedOut() => 1,
        SignedIn() => 2,
      },
    ),
    (_, _) => refresh.value++,
  );
  ref.listen(
    settingsMapProvider.select((s) => s.value?[SettingKeys.onboardingDone]),
    (_, _) => refresh.value++,
  );
  // S15: keeps sync running while the app is, and re-runs the redirect
  // when the first pull on a fresh device ends.
  ref.listen(
    syncStatusProvider.select((s) => s.hydrating),
    (_, _) => refresh.value++,
  );
  ref.listen(
    lastSyncedAtProvider.select((s) => s.value != null),
    (_, _) => refresh.value++,
  );
  ref.listen(syncAuthBridgeProvider, (_, _) {});
  // The first launch was redesigned (topics, leaders, a daily goal). Someone
  // who finished the old one never chose a goal: they see the new one once.
  void offerNewFirstLaunch() {
    final settings = ref.read(settingsMapProvider).value;
    if (settings == null ||
        settings[SettingKeys.onboardingDone] != 'true' ||
        settings[SettingKeys.dailyGoal] != null ||
        ref.read(authControllerProvider) is! SignedIn ||
        ref.read(syncStatusProvider).hydrating ||
        ref.read(lastSyncedAtProvider).value == null) {
      return;
    }
    unawaited(ref.read(onboardingProvider.notifier).startOver());
  }

  // Someone who finished with fewer than 2 leaders sees only that step, once
  // the account has been pulled. Without a goal, the new first launch above
  // asks for the leaders too.
  void askForLeaders() {
    final settings = ref.read(settingsMapProvider).value;
    final ready =
        settings != null &&
        settings[SettingKeys.onboardingDone] == 'true' &&
        settings[SettingKeys.dailyGoal] != null &&
        ref.read(authControllerProvider) is SignedIn &&
        !ref.read(syncStatusProvider).hydrating &&
        ref.read(lastSyncedAtProvider).value != null;
    unawaited(ref.read(leadersOnlyProvider.notifier).check(ready: ready));
  }

  void decide() {
    offerNewFirstLaunch();
    askForLeaders();
  }

  ref.listen(settingsMapProvider, (_, _) => decide());
  ref.listen(lastSyncedAtProvider, (_, _) => decide());
  ref.listen(syncStatusProvider, (_, _) => decide());
  ref.listen(authControllerProvider, (_, _) => decide());
  ref.listen(leadersOnlyProvider, (_, _) => refresh.value++);
  // Only a signed-in user is sent to onboarding, and only once it is known
  // that they need it: settings read, and the account pulled at least once
  // (14.5). Until then, Home.
  bool onboardingDone() {
    final settings = ref.read(settingsMapProvider).value;
    return settings == null ||
        settings[SettingKeys.onboardingDone] == 'true' ||
        ref.read(syncStatusProvider).hydrating ||
        ref.read(lastSyncedAtProvider).value == null;
  }

  final router = buildRouter(
    auth: () => ref.read(authControllerProvider),
    onboardingDone: onboardingDone,
    leadersOnly: () => ref.read(leadersOnlyProvider),
    onboardingPath: () => OnboardingStep.byName(
      ref.read(settingsMapProvider).value?[SettingKeys.onboardingStep],
    ).path,
    refreshListenable: refresh,
  );
  ref.onDispose(() {
    router.dispose();
    refresh.dispose();
  });
  return router;
});
