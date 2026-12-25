// The end of a lesson: turn the idea card over, then a short "Well done"
// with practice when a quiz comes next. The last lesson of a topic skips the
// second part, because the topic's own finish screen follows.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../../core/widgets/widgets.dart';
import '../reminder/reminder_sync.dart';
import '../share/share_idea_sheet.dart';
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

class LessonEndScreen extends ConsumerStatefulWidget {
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
  ConsumerState<LessonEndScreen> createState() => _LessonEndScreenState();
}

class _LessonEndScreenState extends ConsumerState<LessonEndScreen> {
  bool _turned = false;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    // A lesson just ended, so the reminder has a new one to name.
    keepReminderFresh(context);
  }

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
                  if (_turned && !_done)
                    MxIconButton(
                      icon: MxIcons.share,
                      size: 20,
                      label: 'Share this idea',
                      onPressed: () => showShareIdeaSheet(context, widget.idea),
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
            Expanded(
              child: _done ? _WellDone(practice: widget.practice) : _card(),
            ),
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
                  : Row(
                      spacing: 10,
                      children: [
                        Expanded(
                          child: PrimaryButton(
                            label: _turned ? 'Continue' : 'Turn it over',
                            onPressed: _continue,
                          ),
                        ),
                        SaveIdeaButton(idea: widget.idea),
                      ],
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
  const _WellDone({required this.practice});

  final bool practice;

  @override
  Widget build(BuildContext context) {
    final c = context.mx;
    return Stack(
      alignment: Alignment.center,
      children: [
        const Positioned.fill(child: IgnorePointer(child: Confetti())),
        SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: Column(
            children: [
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
                practice
                    ? 'That idea is yours now. Ready to try it out?'
                    : 'That idea is yours now. Find it in your Library.',
                textAlign: TextAlign.center,
                style: MxText.bodyL.copyWith(color: c.textMuted),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
