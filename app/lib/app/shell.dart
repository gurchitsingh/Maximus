// Main tab shell: Home, Library, Feed, Settings (DESIGN_SPEC 7.8, 9).
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/theme/tokens.dart';
import '../core/widgets/mx_nav_bar.dart';

class MainShell extends StatelessWidget {
  const MainShell({super.key, required this.shell});

  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context) {
    // Android Back: any other tab returns to Home; Home leaves the app.
    return PopScope(
      canPop: shell.currentIndex == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) shell.goBranch(0);
      },
      child: Scaffold(
        backgroundColor: context.mx.bg,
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
