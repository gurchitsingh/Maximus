// Floating bottom bar. One widget, two item sets: main tabs (Home, Explore,
// Feed, Library, Profile) and topic tabs (Lessons, Chat, Quiz).
import 'package:material_ui/material_ui.dart';

import '../theme/tokens.dart';
import '../theme/typography.dart';
import 'mx_icon.dart';

@immutable
class MxNavItem {
  const MxNavItem(this.icon, this.label);
  final MxIcons icon;
  final String label;

  static const mainTabs = [
    MxNavItem(MxIcons.home, 'Home'),
    MxNavItem(MxIcons.explore, 'Explore'),
    MxNavItem(MxIcons.cards, 'Feed'),
    MxNavItem(MxIcons.shelf, 'Library'),
    MxNavItem(MxIcons.profile, 'Profile'),
  ];

  static const topicTabs = [
    MxNavItem(MxIcons.book, 'Lessons'),
    MxNavItem(MxIcons.chat, 'Chat'),
    MxNavItem(MxIcons.quiz, 'Quiz'),
  ];
}

class MxNavBar extends StatelessWidget {
  const MxNavBar({
    super.key,
    required this.items,
    required this.currentIndex,
    required this.onSelected,
  });

  final List<MxNavItem> items;
  final int currentIndex;
  final ValueChanged<int> onSelected;

  /// Space a scrolling page under the bar leaves at its end, so its last
  /// item can be scrolled clear of the bar. The page's Scaffold extends
  /// behind the bar and reports its height as bottom padding.
  static double clearance(BuildContext context) =>
      MediaQuery.paddingOf(context).bottom + 24;

  @override
  Widget build(BuildContext context) {
    final c = context.mx;
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: DecoratedBox(
          decoration: ShapeDecoration(
            color: c.surface.withValues(alpha: 0.97),
            shape: const StadiumBorder(),
            shadows: MxElevation.l1,
          ),
          child: SizedBox(
            height: MxSpace.navBarHeight,
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: Row(
                children: [
                  for (var i = 0; i < items.length; i++)
                    Expanded(
                      child: _NavButton(
                        item: items[i],
                        active: i == currentIndex,
                        onTap: () => onSelected(i),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavButton extends StatelessWidget {
  const _NavButton({
    required this.item,
    required this.active,
    required this.onTap,
  });

  final MxNavItem item;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.mx;
    final color = active ? c.text : c.textMuted;
    return Semantics(
      container: true,
      button: true,
      selected: active,
      label: item.label,
      excludeSemantics: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          customBorder: const StadiumBorder(),
          child: AnimatedContainer(
            duration: MxMotion.reduced(context) ? Duration.zero : MxMotion.fade,
            decoration: ShapeDecoration(
              color: active ? c.bg : c.bg.withValues(alpha: 0),
              shape: const StadiumBorder(),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                MxIcon(item.icon, size: 21, color: color),
                const SizedBox(height: 5),
                // Large text shrinks to the tab's width instead of clipping.
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    item.label,
                    maxLines: 1,
                    style: (active ? MxText.navLabelActive : MxText.navLabel)
                        .copyWith(color: color),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
