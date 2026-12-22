// Gives everything under it the colours of one topic (core/theme/
// topic_colors.dart). Sheets opened from inside inherit them.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/theme_controller.dart';
import '../../core/theme/topic_colors.dart';
import '../../core/util/colors.dart';
import '../../data/providers.dart';

class TopicScope extends ConsumerWidget {
  const TopicScope({super.key, required this.titleId, required this.child});

  final String titleId;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(catalogueProvider).value?.title(titleId);
    if (t == null) return child;
    final settings = ref.watch(themeSettingsProvider);
    return Theme(
      data: MxTheme.build(
        settings.variant,
        textSize: settings.textSize,
        colors: topicColors(
          settings.variant,
          hexColor(t.bg),
          hexColor(t.tint),
        ),
      ),
      child: child,
    );
  }
}
