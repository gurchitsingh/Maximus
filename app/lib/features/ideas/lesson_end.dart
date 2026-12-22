// The end of a lesson: turn the idea card over, then a short "Well done"
// with practice when a quiz comes next. The last lesson of a topic skips the
// second part, because the topic's own finish screen follows.
import 'package:material_ui/material_ui.dart';

import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../../core/widgets/widgets.dart';
import 'idea_card.dart';
import 'ideas.dart';

enum LessonEnd { next, practise, journey }

/// Null = closed: stay on the lesson.
Future<LessonEnd?> showLessonEnd(
  BuildContext context, {
  required Idea idea,
  required bool practice,
  required bool last,
}) {
  final still = MxMotion.reduced(context);
  return Navigator.of(context, rootNavigator: true).push<LessonEnd>(
    PageRouteBuilder(
      transitionDuration: still ? Duration.zero : MxMotion.fade,
      reverseTransitionDuration: still ? Duration.zero : MxMotion.fade,
      pageBuilder: (_, _, _) =>
          LessonEndScreen(idea: idea, practice: practice, last: last),
      transitionsBuilder: (_, a, _, child) =>
          FadeTransition(opacity: a, child: child),
    ),
  );
}

class LessonEndScreen extends StatefulWidget {
  const LessonEndScreen({
    super.key,
    required this.idea,
    required this.practice,
    required this.last,
  });

  final Idea idea;

  /// A quick quiz comes right after this lesson.
  final bool practice;

  /// The last lesson of the topic.
  final bool last;

  @override
  State<LessonEndScreen> createState() => _LessonEndScreenState();
}

class _LessonEndScreenState extends State<LessonEndScreen> {
  bool _turned = false;
  bool _done = false;

  void _close([LessonEnd? end]) => Navigator.of(context).pop(end);

  void _continue() {
    if (!_turned) {
      setState(() => _turned = true);
    } else if (widget.last) {
      _close(LessonEnd.next);
    } else {
      setState(() => _done = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.mx;
    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        child: Column(
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: MxSpace.topBarHeight,
              ),
              child: Row(
                children: [
                  const SizedBox(width: 20),
                  Expanded(
                    child: Text(
                      _done ? '' : widget.idea.lesson.heading,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: MxText.rowTitle.copyWith(color: c.text),
                    ),
                  ),
                  MxIconButton(
                    icon: MxIcons.x,
                    size: 20,
                    label: 'Close',
                    onPressed: _close,
                  ),
                  const SizedBox(width: 8),
                ],
              ),
            ),
            Expanded(child: _done ? const _WellDone() : _card()),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: _done
                  ? Column(
                      children: [
                        PrimaryButton(
                          label: widget.practice
                              ? "Let's practise"
                              : 'Next lesson',
                          onPressed: () => _close(
                            widget.practice
                                ? LessonEnd.practise
                                : LessonEnd.next,
                          ),
                        ),
                        MxTextButton(
                          label: widget.practice
                              ? 'Skip to the next lesson'
                              : 'Back to your journey',
                          style: MxTextButtonStyle.plain,
                          onPressed: () => _close(
                            widget.practice
                                ? LessonEnd.next
                                : LessonEnd.journey,
                          ),
                        ),
                      ],
                    )
                  : PrimaryButton(
                      label: _turned ? 'Continue' : 'Turn it over',
                      onPressed: _continue,
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _card() => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: 480, maxWidth: 420),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
        child: IdeaCard(
          idea: widget.idea,
          turned: _turned,
          onTurn: () => setState(() => _turned = !_turned),
        ),
      ),
    ),
  );
}

class _WellDone extends StatelessWidget {
  const _WellDone();

  @override
  Widget build(BuildContext context) {
    final c = context.mx;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 28),
        child: Column(
          children: [
            const SizedBox(
              width: 176,
              height: 170,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Positioned.fill(child: CustomPaint(painter: _StarPainter())),
                  Padding(
                    padding: EdgeInsets.only(top: 14),
                    child: Marky(MarkyPose.cheer, height: 124),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            Semantics(
              header: true,
              child: Text(
                'Well done!',
                textAlign: TextAlign.center,
                style: MxText.display.copyWith(color: c.text),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'That idea is yours now. Find it in your Library.',
              textAlign: TextAlign.center,
              style: MxText.bodyL.copyWith(color: c.textMuted),
            ),
          ],
        ),
      ),
    );
  }
}

/// The gold star behind Marky, with rounded points.
class _StarPainter extends CustomPainter {
  const _StarPainter();

  static const _points = [
    Offset(260, 40),
    Offset(334, 183),
    Offset(493, 210),
    Offset(381, 325),
    Offset(403, 484),
    Offset(260, 413),
    Offset(117, 484),
    Offset(139, 325),
    Offset(27, 210),
    Offset(186, 183),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 520, size.height / 505);
    final path = Path()..addPolygon(_points, true);
    final paint = Paint()..color = const Color(0xFFF4C95D);
    canvas
      ..drawPath(path, paint)
      ..drawPath(
        path,
        paint
          ..style = PaintingStyle.stroke
          ..strokeWidth = 26
          ..strokeJoin = StrokeJoin.round,
      );
  }

  @override
  bool shouldRepaint(_StarPainter old) => false;
}
