// Small shared building blocks: answer option (7.13), settings row (7.20),
// text input (7.19), score tiles (7.15), info card (7.16).
import 'package:material_ui/material_ui.dart';

import '../theme/tokens.dart';
import '../theme/typography.dart';
import 'mx_icon.dart';
import 'section_header.dart';

enum AnswerState { idle, right, wrong }

/// Quiz / guess-the-year option. Never colour alone: icon + word (1.4).
class AnswerOption extends StatelessWidget {
  const AnswerOption({
    super.key,
    required this.label,
    this.state = AnswerState.idle,
    this.wrongWord = 'Not quite',
    this.onPressed,
  });

  final String label;
  final AnswerState state;

  /// "Not quite" (quiz) or "Not this one" (guess the year).
  final String wrongWord;

  /// Null after answering: further taps are ignored. The quiz dims the
  /// options that no longer matter (AnswerMotion).
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final c = context.mx;
    final (
      Color bg,
      Color border,
      Color? fg,
      MxIcons? icon,
      String? word,
    ) = switch (state) {
      AnswerState.idle => (c.surface, c.surface, null, null, null),
      AnswerState.right => (
        c.successContainer,
        c.success,
        c.success,
        MxIcons.check,
        'Right',
      ),
      AnswerState.wrong => (
        c.errorContainer,
        c.error,
        c.error,
        MxIcons.x,
        wrongWord,
      ),
    };
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(MxRadius.option),
      side: BorderSide(color: border, width: 2),
    );
    return Semantics(
      container: true,
      button: true,
      label: word == null ? label : '$label, $word',
      excludeSemantics: true,
      child: Material(
        color: bg,
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          customBorder: shape,
          overlayColor: WidgetStatePropertyAll(c.text.withValues(alpha: 0.08)),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 60),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      label,
                      style: MxText.rowTitle.copyWith(
                        fontWeight: FontWeight.w500,
                        height: 1.35,
                        color: c.text,
                      ),
                    ),
                  ),
                  if (icon != null) ...[
                    const SizedBox(width: 12),
                    Container(
                      width: 26,
                      height: 26,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: fg,
                      ),
                      child: MxIcon(
                        icon,
                        size: 15,
                        strokeWidth: 3.2,
                        color: c.bg,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Explanation box shown after answering.
class ExplanationBox extends StatelessWidget {
  const ExplanationBox(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) {
    final c = context.mx;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: c.surfaceRaised,
        borderRadius: BorderRadius.circular(MxRadius.tile),
      ),
      child: Text(text, style: MxText.body.copyWith(color: c.text)),
    );
  }
}

/// Settings list row: min h60, top divider, label left, value or arrow right.
class SettingsRow extends StatelessWidget {
  const SettingsRow({
    super.key,
    required this.label,
    this.value,
    this.showArrow = false,
    this.destructive = false,
    this.onTap,
  });

  final String label;
  final String? value;
  final bool showArrow;

  /// "Clear my data": label in error colour, 800 16; value as a 13 hint.
  final bool destructive;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.mx;
    return Semantics(
      container: true,
      button: onTap != null,
      child: InkWell(
        onTap: onTap,
        overlayColor: WidgetStatePropertyAll(c.text.withValues(alpha: 0.08)),
        child: Container(
          constraints: const BoxConstraints(minHeight: 60),
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: destructive
                      ? MxText.rowTitle.copyWith(color: c.error, height: 1.0)
                      : MxText.listRow.copyWith(color: c.text),
                ),
              ),
              if (value != null) ...[
                const SizedBox(width: 12),
                // Align fills the slot so the value sits flush right.
                Flexible(
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: Text(
                      value!,
                      textAlign: TextAlign.right,
                      style: destructive
                          ? MxText.sub.copyWith(color: c.textMuted)
                          : MxText.listValue.copyWith(color: c.textMuted),
                    ),
                  ),
                ),
              ],
              if (showArrow)
                Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: MxIcon(
                    MxIcons.chevronRight,
                    size: 18,
                    color: c.textMuted,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Settings rows on one card, under a small heading.
class SettingsGroup extends StatelessWidget {
  const SettingsGroup({super.key, this.label, required this.children});

  final String? label;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final c = context.mx;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (label case final l?) ...[
            Padding(
              padding: const EdgeInsets.only(left: 4, bottom: 10),
              child: Semantics(
                header: true,
                child: Text(l, style: MxText.hint.copyWith(color: c.textMuted)),
              ),
            ),
          ],
          Material(
            color: c.surface,
            borderRadius: BorderRadius.circular(MxRadius.emptyArt),
            clipBehavior: Clip.antiAlias,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: children,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Text input: h56, radius 16, 2 dp divider; focus ring accent (11.14).
class MxTextField extends StatelessWidget {
  const MxTextField({
    super.key,
    this.controller,
    this.hint,
    this.enabled = true,
    this.radius = MxRadius.tile,
    this.onSubmitted,
  });

  final TextEditingController? controller;
  final String? hint;
  final bool enabled;

  /// 16 for forms; 26 for the chat composer (h52 pill).
  final double radius;
  final ValueChanged<String>? onSubmitted;

  @override
  Widget build(BuildContext context) {
    final c = context.mx;
    OutlineInputBorder b(Color color) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(radius),
      borderSide: BorderSide(color: color, width: 2),
    );
    return Opacity(
      opacity: enabled ? 1 : 0.4,
      child: TextField(
        controller: controller,
        enabled: enabled,
        onSubmitted: onSubmitted,
        style: MxText.input.copyWith(color: c.text),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: MxText.input.copyWith(color: c.textMuted),
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 18,
          ),
          enabledBorder: b(c.divider),
          disabledBorder: b(c.divider),
          focusedBorder: b(c.accentOnLight),
          errorBorder: b(c.error),
          focusedErrorBorder: b(c.error),
        ),
      ),
    );
  }
}

/// Home quiz score tile: "5/6" in success colour + topic name.
class ScoreTile extends StatelessWidget {
  const ScoreTile({
    super.key,
    required this.score,
    required this.topic,
    this.compact = false,
  });

  final String score;
  final String topic;

  /// Smaller type for a worded result ("Strong, 9 of 12").
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final c = context.mx;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(MxRadius.option),
        border: Border.all(color: c.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            score,
            style: MxText.scoreXL.copyWith(
              fontSize: compact ? 18 : 28,
              color: c.success,
            ),
          ),
          const SizedBox(height: 4),
          Text(topic, style: MxText.sub.copyWith(color: c.textMuted)),
        ],
      ),
    );
  }
}

/// Empty scores: 2 dp dashed divider border, question icon 32 + copy.
class EmptyScores extends StatelessWidget {
  const EmptyScores({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.mx;
    return CustomPaint(
      painter: _DashedBorder(color: c.divider, radius: MxRadius.option),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Row(
          children: [
            MxIcon(MxIcons.quiz, size: 32, color: c.textMuted),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                'No quizzes yet. Finish a topic and your scores land here.',
                style: MxText.body.copyWith(
                  fontWeight: FontWeight.w600,
                  height: 1.4,
                  color: c.textMuted,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DashedBorder extends CustomPainter {
  _DashedBorder({required this.color, required this.radius});
  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Offset.zero & size,
          Radius.circular(radius),
        ).deflate(1),
      );
    for (final m in path.computeMetrics()) {
      for (double d = 0; d < m.length; d += 10) {
        canvas.drawPath(m.extractPath(d, d + 6), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorder old) => old.color != color;
}

/// Info card (On this day): kicker, title, muted body.
class InfoCard extends StatelessWidget {
  const InfoCard({
    super.key,
    required this.kicker,
    required this.title,
    required this.body,
  });

  final String kicker;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final c = context.mx;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(MxRadius.resume),
        border: Border.all(color: c.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Kicker(kicker),
          const SizedBox(height: 10),
          Text(title, style: MxText.otdTitle.copyWith(color: c.text)),
          const SizedBox(height: 6),
          Text(body, style: MxText.body.copyWith(color: c.textMuted)),
        ],
      ),
    );
  }
}
