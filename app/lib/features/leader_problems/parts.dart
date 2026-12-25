// Pieces the problem, pair and playbook pages share.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../../core/widgets/widgets.dart';
import '../../data/models/leader.dart';
import '../../data/repositories/story_repository.dart';

/// A pushed page: the top bar over its own scroll area.
class LeaderPage extends StatelessWidget {
  const LeaderPage({super.key, required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Column(
        children: [
          MxPushedTopBar(title: title),
          Expanded(child: child),
        ],
      ),
    ),
  );
}

/// The leaders index, with its loading and error states.
class WithLeaders extends ConsumerWidget {
  const WithLeaders({super.key, required this.builder});

  final Widget Function(BuildContext context, LeadersIndex index) builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) => ref
      .watch(leadersIndexProvider)
      .when(
        data: (index) => builder(context, index),
        loading: () => const LoadingState(),
        error: (_, _) =>
            ErrorState(onRetry: () => ref.invalidate(leadersIndexProvider)),
      );
}

/// A rounded card that is one button.
class TapCard extends StatelessWidget {
  const TapCard({
    super.key,
    required this.onPressed,
    required this.child,
    this.padding = const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
    this.minHeight = 66,
  });

  final VoidCallback onPressed;
  final Widget child;
  final EdgeInsets padding;
  final double minHeight;

  @override
  Widget build(BuildContext context) => MxPressable(
    onPressed: onPressed,
    fill: context.mx.surface,
    overlay: context.mx.text.withValues(alpha: 0.08),
    borderRadius: BorderRadius.circular(MxRadius.resume),
    child: ConstrainedBox(
      constraints: BoxConstraints(
        minHeight: minHeight,
        minWidth: double.infinity,
      ),
      child: Padding(
        padding: padding,
        child: Align(
          alignment: Alignment.centerLeft,
          heightFactor: 1,
          child: child,
        ),
      ),
    ),
  );
}

/// The full-width fully round choice used for two-way questions.
class ChoicePill extends StatelessWidget {
  const ChoicePill({
    super.key,
    required this.label,
    required this.onPressed,
    this.chosen = false,
    this.toggled,
    this.fill,
  });

  final String label;
  final VoidCallback onPressed;
  final bool chosen;
  final bool? toggled;

  /// The unchosen fill; raised surface when null.
  final Color? fill;

  @override
  Widget build(BuildContext context) {
    final c = context.mx;
    return ConstrainedBox(
      constraints: const BoxConstraints(
        minHeight: 52,
        minWidth: double.infinity,
      ),
      child: MxPressable(
        onPressed: onPressed,
        toggled: toggled,
        fill: chosen ? c.accent : (fill ?? c.surfaceRaised),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Center(
            heightFactor: 1,
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: MxText.buttonM.copyWith(
                color: chosen ? c.onAccent : c.text,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
