// One line to tap: icon, two lines of text, an arrow.
import 'package:material_ui/material_ui.dart';

import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../../core/widgets/widgets.dart';

class SlimRow extends StatelessWidget {
  const SlimRow({
    super.key,
    required this.icon,
    required this.title,
    required this.body,
    required this.onTap,
  });

  final MxIcons icon;
  final String title;
  final String body;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.mx;
    return MxPressable(
      onPressed: onTap,
      fill: c.surface,
      borderRadius: BorderRadius.circular(MxRadius.resume),
      semanticLabel: '$title. $body',
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 72),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 16, 12),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: c.surfaceRaised,
                  borderRadius: BorderRadius.circular(MxRadius.thumb),
                ),
                child: MxIcon(icon, size: 20, color: c.accentOnLight),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: MxText.rowTitle.copyWith(
                        fontWeight: FontWeight.w600,
                        height: 1.3,
                        color: c.text,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      body,
                      style: MxText.sub.copyWith(
                        fontWeight: FontWeight.w400,
                        color: c.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              MxIcon(MxIcons.chevronRight, size: 18, color: c.textMuted),
            ],
          ),
        ),
      ),
    );
  }
}
