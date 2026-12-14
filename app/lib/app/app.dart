import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/theme/app_theme.dart';
import '../core/theme/theme_controller.dart';
import '../core/widgets/mx_logo.dart';
import 'router.dart';

/// Upper bound for the OS text scale (200%).
const double kMaxTextScale = 2.0;

class MaximusApp extends ConsumerWidget {
  const MaximusApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(themeSettingsProvider);
    final theme = MxTheme.build(settings.variant, textSize: settings.textSize);
    return MaterialApp.router(
      title: kAppName,
      debugShowCheckedModeBanner: false,
      theme: theme,
      routerConfig: ref.watch(routerProvider),
      builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: MxTheme.systemOverlay(settings.variant),
        // Respect the OS font scale up to 200% (WCAG 1.4.4). The cap stops
        // runaway values from breaking fixed-size art.
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: kMaxTextScale,
          child: child!,
        ),
      ),
    );
  }
}
