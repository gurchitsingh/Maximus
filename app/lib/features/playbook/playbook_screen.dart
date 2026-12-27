// The habits the person saved (docs/LEADERS_CONTRACT.md, picture 13): today's
// first, then the rest, then the choices made between two leaders. Tapping a
// habit edits or removes it; tapping a choice opens its pair.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/router.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../../core/widgets/widgets.dart';
import '../../data/models/leader.dart';
import '../../data/providers.dart';
import '../../data/records/record_store.dart';
import '../../data/repositories/story_repository.dart';
import '../leader_problems/parts.dart';
import '../shared/story_image.dart';
import 'habits.dart';
import 'note_field.dart';

class PlaybookScreen extends ConsumerStatefulWidget {
  const PlaybookScreen({super.key});

  @override
  ConsumerState<PlaybookScreen> createState() => _PlaybookScreenState();
}

class _PlaybookScreenState extends ConsumerState<PlaybookScreen> {
  /// Kept while the page is open, so answering does not swap the card.
  String? _today;

  @override
  Widget build(BuildContext context) =>
      LeaderPage(title: 'My playbook', child: _body(context));

  Widget _body(BuildContext context) {
    final saved = ref.watch(recordsProvider(RecordKind.habit));
    final chosen = ref.watch(recordsProvider(RecordKind.pairChoice));
    final records = saved.value;
    final picks = chosen.value;
    if (records == null || picks == null) {
      return saved.hasError || chosen.hasError
          ? ErrorState(
              onRetry: () {
                ref.invalidate(recordsProvider(RecordKind.habit));
                ref.invalidate(recordsProvider(RecordKind.pairChoice));
              },
            )
          : const LoadingState();
    }

    // The pair's question and the leader's name come from the leaders index,
    // asked for only when there is a choice to show.
    final index = picks.isEmpty ? null : ref.watch(leadersIndexProvider);
    if (index != null && index.isLoading && !index.hasValue) {
      return const LoadingState();
    }
    final choices = <(LeaderPair, LeaderSummary)>[];
    for (final r in [
      ...picks,
    ]..sort((a, b) => b.updatedAt.compareTo(a.updatedAt))) {
      final pair = index?.value?.pairs.where((p) => p.id == r.key).firstOrNull;
      final id = r.data['leader_id'];
      final leader = id is String ? index?.value?.leader(id) : null;
      if (pair != null && leader != null) choices.add((pair, leader));
    }

    final leaders = <String, AsyncValue<Leader>>{
      for (final r in records)
        habitKey(r.key).leaderId: ref.watch(
          leaderProvider(habitKey(r.key).leaderId),
        ),
    };
    if (leaders.values.any((l) => l.isLoading && !l.hasValue)) {
      return const LoadingState();
    }
    final habits = <Habit>[];
    for (final r in records) {
      final key = habitKey(r.key);
      final leader = leaders[key.leaderId]!.value;
      final card = leader?.chapters
          .expand((c) => c.cards)
          .where((c) => c.id == key.cardId)
          .firstOrNull;
      if (leader != null && card != null) habits.add(Habit(r, leader, card));
    }
    habits.sort((a, b) => b.record.updatedAt.compareTo(a.record.updatedAt));
    if (habits.isEmpty && leaders.values.any((l) => l.hasError)) {
      return ErrorState(
        onRetry: () {
          for (final id in leaders.keys) {
            ref.invalidate(leaderProvider(id));
          }
        },
      );
    }
    if (habits.isEmpty && choices.isEmpty) {
      // Choices that could not be read are not an empty playbook.
      return index != null && index.hasError && !index.hasValue
          ? ErrorState(onRetry: () => ref.invalidate(leadersIndexProvider))
          : const _NoHabits();
    }

    final today = habits.isEmpty
        ? null
        : habits.where((h) => h.key == _today).firstOrNull ??
              todaysHabit(habits);
    _today = today?.key;
    final rest = [
      for (final h in habits)
        if (h.key != today?.key) h,
    ];
    Widget heading(String text) => Semantics(
      header: true,
      child: Text(text, style: MxText.section.copyWith(color: context.mx.text)),
    );
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 40),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      children: [
        if (today != null)
          _TodayCard(
            key: ValueKey(today.key),
            habit: today,
            onEdit: () => _edit(today),
          ),
        if (rest.isNotEmpty) ...[
          const SizedBox(height: 36),
          heading('Your habits'),
          const SizedBox(height: 16),
          for (final h in rest)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _HabitRow(habit: h, onPressed: () => _edit(h)),
            ),
        ],
        if (choices.isNotEmpty) ...[
          if (today != null) const SizedBox(height: 36),
          heading('Your choices'),
          const SizedBox(height: 16),
          for (final (pair, leader) in choices)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _ChoiceRow(pair: pair, leader: leader),
            ),
        ],
      ],
    );
  }

  Future<void> _edit(Habit habit) => showMxBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    builder: (_) => _EditHabit(habit),
  );
}

class _NoHabits extends StatelessWidget {
  const _NoHabits();

  @override
  Widget build(BuildContext context) => EmptyState(
    art: const Max(MaxPose.note, height: 150),
    title: 'No habits yet',
    body: 'Read a leader’s story and save something to try today.',
    actionLabel: 'Meet the leaders',
    onAction: () => context.push(AppRoute.leaders.path),
  );
}

class _TodayCard extends ConsumerWidget {
  const _TodayCard({super.key, required this.habit, required this.onEdit});

  final Habit habit;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.mx;
    final store = ref.read(recordStoreProvider);
    final ring = BorderSide(color: c.accent, width: 2);
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(MxRadius.sheet),
        border: Border(
          top: ring,
          left: ring,
          right: ring,
          bottom: ring.copyWith(width: 5),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            button: true,
            onTapHint: 'edit or remove',
            child: InkWell(
              onTap: onEdit,
              borderRadius: BorderRadius.circular(MxRadius.tile),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(13),
                        child: SizedBox.square(
                          dimension: 44,
                          child: StoryImage('leader:${habit.leader.id}'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Today, from ${habit.leader.name}',
                          style: MxText.hint.copyWith(color: c.textMuted),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    habit.text,
                    style: MxText.feedFact.copyWith(color: c.text),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
          if (habit.asks(ref.watch(databaseProvider).clock().toLocal()))
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: ChoicePill(
                      label: 'It worked',
                      chosen: true,
                      onPressed: () =>
                          habit.save(store, status: HabitStatus.worked),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ChoicePill(
                      label: 'Not yet',
                      onPressed: () =>
                          habit.save(store, status: HabitStatus.notYet),
                    ),
                  ),
                ],
              ),
            )
          else
            NoteField(
              initial: habit.note,
              onChanged: (note) => habit.save(store, note: note),
            ),
        ],
      ),
    );
  }
}

class _HabitRow extends StatelessWidget {
  const _HabitRow({required this.habit, required this.onPressed});

  final Habit habit;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final c = context.mx;
    final worked = habit.status == HabitStatus.worked;
    return TapCard(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      onPressed: onPressed,
      child: Row(
        children: [
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  habit.text,
                  style: MxText.rowTitle.copyWith(color: c.text, height: 1.35),
                ),
                const SizedBox(height: 3),
                Text(
                  '${habit.leader.name}, ${habit.status.label}',
                  style: MxText.sub.copyWith(color: c.textMuted),
                ),
              ],
            ),
          ),
          if (worked) ...[
            const SizedBox(width: 14),
            Container(
              width: 28,
              height: 28,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: c.success,
              ),
              child: MxIcon(
                MxIcons.check,
                size: 16,
                strokeWidth: 3.2,
                color: c.bg,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// One choice between two leaders; opens the pair.
class _ChoiceRow extends StatelessWidget {
  const _ChoiceRow({required this.pair, required this.leader});

  final LeaderPair pair;
  final LeaderSummary leader;

  @override
  Widget build(BuildContext context) {
    final c = context.mx;
    return TapCard(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      onPressed: () =>
          context.push(AppRoute.leaderPair.location({'pairId': pair.id})),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            pair.question,
            style: MxText.rowTitle.copyWith(color: c.text, height: 1.35),
          ),
          const SizedBox(height: 3),
          Text(leader.name, style: MxText.sub.copyWith(color: c.textMuted)),
        ],
      ),
    );
  }
}

/// Note, status and Remove for one habit.
class _EditHabit extends ConsumerWidget {
  const _EditHabit(this.opened);

  final Habit opened;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.mx;
    final store = ref.read(recordStoreProvider);
    final record = ref
        .watch(recordsProvider(RecordKind.habit))
        .value
        ?.where((r) => r.key == opened.key)
        .firstOrNull;
    // The latest note and status, so saving one keeps the other.
    final habit = record == null ? opened : opened.withRecord(record);
    return Padding(
      // Stay above the keyboard while the note is typed.
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(habit.text, style: MxText.section.copyWith(color: c.text)),
          const SizedBox(height: 16),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (label, status) in const [
                  ('It worked', HabitStatus.worked),
                  ('Not yet', HabitStatus.notYet),
                ]) ...[
                  if (status == HabitStatus.notYet) const SizedBox(width: 10),
                  Expanded(
                    child: ChoicePill(
                      label: label,
                      chosen: habit.status == status,
                      toggled: habit.status == status,
                      onPressed: () => habit.save(store, status: status),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),
          NoteField(
            initial: opened.note,
            onChanged: (note) => habit.save(store, note: note),
          ),
          const SizedBox(height: 12),
          SecondaryButton(
            label: 'Remove habit',
            onPressed: () {
              Navigator.of(context).pop();
              store.remove(RecordKind.habit, habit.key);
            },
          ),
        ],
      ),
    );
  }
}
