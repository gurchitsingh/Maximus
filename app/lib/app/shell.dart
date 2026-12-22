// Main tab shell: Home, Explore, Feed, Library, Profile.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/theme/tokens.dart';
import '../core/widgets/mx_nav_bar.dart';
import '../features/streak/streak.dart' show nowProvider;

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

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final shell = widget.shell;
    // Android Back: any other tab returns to Home; Home leaves the app.
    return PopScope(
      canPop: shell.currentIndex == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) shell.goBranch(0);
      },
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
    );
  }
}
