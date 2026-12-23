// Top app bars (DESIGN_SPEC 7.9). Library and Feed have none.
import 'package:material_ui/material_ui.dart';

import '../theme/tokens.dart';
import '../theme/typography.dart';
import 'buttons.dart';
import 'mx_icon.dart';

/// Tab screens: h64 (grows with large text), pad 0 12 0 20. Optional leading (Home logo) and
/// trailing (Settings button).
class MxTabTopBar extends StatelessWidget {
  const MxTabTopBar({
    super.key,
    required this.title,
    this.leading,
    this.trailing,
  });

  final String title;
  final Widget? leading;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: MxSpace.topBarHeight),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 12, 4),
        child: Row(
          children: [
            if (leading != null) ...[leading!, const SizedBox(width: 12)],
            Expanded(
              child: Semantics(
                header: true,
                child: Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: MxText.screenTitle.copyWith(color: context.mx.text),
                ),
              ),
            ),
            ?trailing,
          ],
        ),
      ),
    );
  }
}

/// Lesson, quiz and result screens: what this is on the left, a way out on
/// the right.
class MxFocusBar extends StatelessWidget {
  const MxFocusBar({
    super.key,
    required this.title,
    this.subtitle,
    this.onClose,
    this.actions = const [],
  });

  final String title;
  final String? subtitle;
  final VoidCallback? onClose;

  /// Round buttons before the close button.
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final c = context.mx;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: MxSpace.topBarHeight),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 6, 16, 6),
        child: Row(
          spacing: 8,
          children: [
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    header: true,
                    child: Text(
                      title,
                      maxLines: subtitle == null ? 2 : 1,
                      overflow: TextOverflow.ellipsis,
                      style: MxText.rowTitle.copyWith(color: c.text),
                    ),
                  ),
                  if (subtitle case final s?) ...[
                    const SizedBox(height: 2),
                    Text(
                      s,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: MxText.sub.copyWith(
                        fontWeight: FontWeight.w400,
                        color: c.textMuted,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            ...actions,
            RoundButton(
              icon: MxIcons.x,
              label: 'Back',
              onPressed: onClose ?? () => Navigator.of(context).maybePop(),
            ),
          ],
        ),
      ),
    );
  }
}

/// Pushed screens: h64 (grows with large text), pad 0 12 0 4, Back + title, or Back + kicker and
/// subtitle (topic screens).
class MxPushedTopBar extends StatelessWidget {
  const MxPushedTopBar({
    super.key,
    required this.title,
    this.kicker,
    this.kickerColor,
    this.onBack,
    this.trailing,
  });

  /// Screen title, or the subtitle when [kicker] is set.
  final String title;

  /// Topic name, coloured with the topic tint.
  final String? kicker;
  final Color? kickerColor;
  final VoidCallback? onBack;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final c = context.mx;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: MxSpace.topBarHeight),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 4, 12, 4),
        child: Row(
          children: [
            MxIconButton(
              icon: MxIcons.chevronLeft,
              label: 'Back',
              onPressed: onBack ?? () => Navigator.of(context).maybePop(),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: kicker == null
                  ? Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: MxText.screenTitle.copyWith(color: c.text),
                    )
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          kicker!,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: MxText.kicker.copyWith(
                            color: kickerColor ?? c.accentText,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: MxText.rowTitleL.copyWith(color: c.text),
                        ),
                      ],
                    ),
            ),
            ?trailing,
          ],
        ),
      ),
    );
  }
}
