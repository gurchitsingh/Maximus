import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/theme/app_theme.dart';
import '../core/theme/theme_controller.dart';
import '../core/util/haptics.dart';
import '../core/widgets/mx_logo.dart';
import '../data/db/tables/user_tables.dart' show SettingKeys;
import '../data/providers.dart' show settingsMapProvider;
import '../features/reminder/reminder_sync.dart';
import 'router.dart';

/// Upper bound for the OS text scale (115%).
const double kMaxTextScale = 1.15;

class MaximusApp extends ConsumerWidget {
  const MaximusApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // From the start: after a restart the text and time are set again.
    keepReminderFresh(context);
    final settings = ref.watch(themeSettingsProvider);
    MxHaptics.enabled = ref.watch(
      settingsMapProvider.select(
        (s) => s.value?[SettingKeys.vibration] != 'off',
      ),
    );
    final theme = MxTheme.build(settings.variant, textSize: settings.textSize);
    return MaterialApp.router(
      title: kAppName,
      debugShowCheckedModeBanner: false,
      theme: theme,
      routerConfig: ref.watch(routerProvider),
      builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: MxTheme.systemOverlay(settings.variant),
        // Follow the OS font scale only up to kMaxTextScale: larger made
        // text far too big on real phones.
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: kMaxTextScale,
          child: child!,
        ),
      ),
    );
  }
}
