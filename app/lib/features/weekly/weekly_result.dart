// The result of a weekly test: the score, a bar per topic or leader, and the
// lessons behind what was missed.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../../core/widgets/widgets.dart';
import '../../domain/weekly/weekly_test.dart';
import 'question_lookup.dart';
import 'question_page.dart';
import 'slim_row.dart';
import 'weekly_providers.dart';

class WeeklyResult extends ConsumerWidget {
  const WeeklyResult({
    super.key,
    required this.monday,
    required this.score,
    required this.celebrate,
  });

  /// The key of the stored result.
  final String monday;
  final WeeklyScore score;

  /// Just finished, not looked at again.
  final bool celebrate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.mx;
    final s = score;
    final good = s.share >= 0.5;
    final parts = [
      for (final p in s.parts)
        if (ref.watch(partNameProvider(p.id)) case final name?) (name, p),
    ];
    final missed = s.wrongIds.length;
    return Stack(
      fit: StackFit.expand,
      children: [
        Column(
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: RoundButton(
                  icon: MxIcons.x,
                  label: 'Close',
                  onPressed: () => leavePage(context),
                ),
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: PopIn(
                        child: Max(
                          good ? MaxPose.cheer : MaxPose.shrug,
                          height: 122,
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Semantics(
                      header: true,
                      label: '${s.score} of ${s.total}',
                      excludeSemantics: true,
                      child: CountUp(
                        value: s.score,
                        builder: (_, n) => Text(
                          '$n of ${s.total}',
                          textAlign: TextAlign.center,
                          style: MxText.scoreXL.copyWith(
                            fontSize: 44,
                            color: c.text,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      weeklyLine(s),
                      textAlign: TextAlign.center,
                      style: MxText.bodyL.copyWith(color: c.textMuted),
                    ),
                    if (parts.isNotEmpty) ...[
                      const SizedBox(height: 26),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 20,
                        ),
                        decoration: BoxDecoration(
                          color: c.surface,
                          borderRadius: BorderRadius.circular(26),
                        ),
                        child: Column(
                          spacing: 18,
                          children: [
                            for (final (name, p) in parts) _PartBar(name, p),
                          ],
                        ),
                      ),
                    ],
                    if (missed > 0) ...[
                      _ReadAgain(monday),
                      const SizedBox(height: 18),
                      Text(
                        missed == 1
                            ? 'The one you missed will come back.'
                            : 'The $missed you missed will come back, '
                                  'one a day.',
                        textAlign: TextAlign.center,
                        style: MxText.body.copyWith(
                          fontSize: 14,
                          color: c.textMuted,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              child: PrimaryButton(
                label: 'Done',
                onPressed: () => leavePage(context),
              ),
            ),
          ],
        ),
        if (celebrate && s.share >= 0.7 && !MxMotion.reduced(context))
          const IgnorePointer(child: Confetti()),
      ],
    );
  }
}

class _PartBar extends StatelessWidget {
  const _PartBar(this.name, this.part);

  final String name;
  final PartScore part;

  @override
  Widget build(BuildContext context) {
    final c = context.mx;
    final style = MxText.rowTitle.copyWith(fontWeight: FontWeight.w600);
    return Semantics(
      container: true,
      label: '$name, ${part.right} of ${part.total}',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(name, style: style.copyWith(color: c.text)),
              ),
              const SizedBox(width: 12),
              Text(
                '${part.right} of ${part.total}',
                style: style.copyWith(color: c.textMuted),
              ),
            ],
          ),
          const SizedBox(height: 9),
          MxProgressBar(
            value: part.right / part.total,
            fill: c.success,
            quiz: true,
          ),
        ],
      ),
    );
  }
}

class _ReadAgain extends ConsumerWidget {
  const _ReadAgain(this.monday);

  final String monday;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final again = ref.watch(readAgainProvider(monday));
    final rows = again.value ?? const <ReadAgain>[];
    final failed = again.hasError && !again.isLoading;
    if (rows.isEmpty && !failed && !again.isLoading) {
      return const SizedBox.shrink();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 30),
        const SectionHeader(
          title: 'Read these again',
          padding: EdgeInsets.zero,
        ),
        const SizedBox(height: MxSpace.headingToContent),
        if (failed)
          Row(
            children: [
              Expanded(
                child: Text(
                  'Could not load your lessons.',
                  style: MxText.body.copyWith(color: context.mx.textMuted),
                ),
              ),
              MxTextButton(
                label: 'Try again',
                onPressed: () {
                  refetchQuestions(ref);
                  ref.invalidate(readAgainProvider(monday));
                },
              ),
            ],
          )
        else if (rows.isEmpty)
          const Skeleton(height: 72, radius: MxRadius.resume)
        else
          Column(
            spacing: 10,
            children: [
              for (final r in rows)
                SlimRow(
                  icon: MxIcons.book,
                  title: r.lesson.heading,
                  body: '${r.topic}, lesson ${r.lesson.index}',
                  onTap: () => openLesson(context, r.lesson, r.page),
                ),
            ],
          ),
      ],
    );
  }
}
