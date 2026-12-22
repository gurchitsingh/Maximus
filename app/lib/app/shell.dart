// Main tab shell: Home, Explore, Feed, Library, Profile.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/theme/tokens.dart';
import '../core/theme/typography.dart';
import '../core/widgets/mx_icon.dart';
import '../core/widgets/mx_nav_bar.dart';
import '../data/providers.dart';
import '../features/quiz/quiz_providers.dart' show quizResultsProvider;
import '../features/streak/streak.dart';

typedef _Goal = ({int today, int goal, int days});

/// Null until progress has loaded.
final _goalProvider = Provider<_Goal?>((ref) {
  if (!ref.watch(progressProvider).hasValue ||
      !ref.watch(quizResultsProvider).hasValue) {
    return null;
  }
  final s = ref.watch(streakProvider);
  return (today: s.today, goal: ref.watch(dailyGoalProvider), days: s.current);
});

void _toast(ScaffoldMessengerState messenger, int days) {
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: const Color(0xFFFFFFFF),
        shape: const StadiumBorder(),
        margin: const EdgeInsets.fromLTRB(44, 0, 44, 14),
        padding: const EdgeInsets.fromLTRB(10, 10, 20, 10),
        duration: const Duration(seconds: 3),
        content: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              alignment: Alignment.center,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: Color(0xFFFBE8D6),
              ),
              child: const MxIcon(MxIcons.flame, size: 22, color: flameColor),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '$days ${daysInARow(days)}',
                    style: MxText.rowTitle.copyWith(color: MxFixed.inkOnTint),
                  ),
                  Text(
                    'Daily goal reached',
                    style: MxText.sub.copyWith(
                      fontWeight: FontWeight.w400,
                      color: const Color(0xFF62656B),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
}

class MainShell extends ConsumerStatefulWidget {
  const MainShell({super.key, required this.shell});

  final StatefulNavigationShell shell;

  @override
  ConsumerState<MainShell> createState() => _MainShellState();
}

class _MainShellState extends ConsumerState<MainShell> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // Back from the background it may be another day: greeting, streak and
    // the daily cards follow.
    _lifecycle = AppLifecycleListener(
      onResume: () => ref.invalidate(nowProvider),
    );
  }

  /// Days in a row to announce, until a tab is on screen to do it on: over a
  /// lesson or a quiz it would cover the buttons.
  int? _reached;

  /// The tabs' own messenger, so a toast stays behind on the tab when another
  /// page opens over it.
  final _messenger = GlobalKey<ScaffoldMessengerState>();

  void _sayReached() {
    final days = _reached;
    if (days == null || !TickerMode.valuesOf(context).enabled) return;
    _reached = null;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_messenger.currentState case final m?) _toast(m, days);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sayReached();
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Reached today's goal. The first value (progress still loading) never
    // counts.
    ref.listen(_goalProvider, (before, now) {
      if (before == null || now == null) return;
      if (before.today < now.goal && now.today >= now.goal) {
        _reached = now.days;
        _sayReached();
      }
    });
    final shell = widget.shell;
    // Android Back: any other tab returns to Home; Home leaves the app.
    return PopScope(
      canPop: shell.currentIndex == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) shell.goBranch(0);
      },
      child: ScaffoldMessenger(
        key: _messenger,
        child: Scaffold(
          backgroundColor: context.mx.bg,
          // Pages scroll behind the floating bar.
          extendBody: true,
          body: shell,
          bottomNavigationBar: MxNavBar(
            items: MxNavItem.mainTabs,
            currentIndex: shell.currentIndex,
            // Tapping the active tab returns that tab to its first page.
            onSelected: (i) =>
                shell.goBranch(i, initialLocation: i == shell.currentIndex),
          ),
        ),
      ),
    );
  }
}
