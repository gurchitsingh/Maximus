// The cards you tap through. It opens at [chapterId] and runs on into the
// chapters after it; the bars on top count every card of the leader.
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../../core/widgets/widgets.dart';
import '../../data/models/leader.dart';
import '../../data/records/record_store.dart';
import '../../data/repositories/story_repository.dart';
import '../share/source_sheet.dart';
import '../shared/story_image.dart';

class ChapterScreen extends ConsumerWidget {
  const ChapterScreen({
    super.key,
    required this.leaderId,
    required this.chapterId,
  });

  final String leaderId;
  final String chapterId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final leader = ref.watch(leaderProvider(leaderId));
    final value = leader.value;
    if (value != null &&
        value.chapters.any((c) => c.id == chapterId && c.cards.isNotEmpty)) {
      return _Story(leader: value, chapterId: chapterId);
    }
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const MxPushedTopBar(title: 'Chapter'),
            Expanded(
              child: leader.isLoading
                  ? const LoadingState()
                  : leader.hasError
                  ? ErrorState(
                      onRetry: () => ref.invalidate(leaderProvider(leaderId)),
                    )
                  : const EmptyState(
                      title: 'Coming soon',
                      body: 'This chapter is still being written.',
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Story extends ConsumerStatefulWidget {
  const _Story({required this.leader, required this.chapterId});

  final Leader leader;
  final String chapterId;

  @override
  ConsumerState<_Story> createState() => _StoryState();
}

class _StoryState extends ConsumerState<_Story> {
  late final List<(LeaderChapter, LeaderCard)> _cards = [
    for (final ch in widget.leader.chapters)
      for (final card in ch.cards) (ch, card),
  ];
  late int _at = _cards.indexWhere((e) => e.$1.id == widget.chapterId);

  /// What was picked on each choice card, by card id.
  final _picks = <String, int>{};

  /// Listened to here: a page underneath is paused and would not load them.
  late final ProviderSubscription<AsyncValue<List<StoredRecord>>> _done;

  /// Chapter records reached and not yet looked up.
  final _toSave = <String>{};

  @override
  void initState() {
    super.initState();
    _done = ref.listenManual(
      recordsProvider(RecordKind.chapter),
      (_, _) => _save(),
    );
    _reached();
  }

  /// A chapter is done when its last card has been reached.
  void _reached() {
    final (chapter, card) = _cards[_at];
    if (card.id != chapter.cards.last.id) return;
    _toSave.add('${widget.leader.id}.${chapter.id}');
    _save();
  }

  /// Once only: saving it again would make the weekly test count an old
  /// chapter as this week's reading. Waits for the records to load first.
  void _save() {
    final saved = _done.read().value;
    if (saved == null) return;
    for (final key in _toSave) {
      if (saved.any((r) => r.key == key)) continue;
      ref.read(recordStoreProvider).put(RecordKind.chapter, key);
    }
    _toSave.clear();
  }

  void _close() => Navigator.of(context).maybePop();

  void _go(int to) {
    if (to < 0 || to >= _cards.length) {
      _close();
      return;
    }
    setState(() => _at = to);
    _reached();
  }

  /// "You said: keep the high ground." on the card after a choice.
  String? _said() {
    if (_at == 0 || _cards[_at].$2.type != LeaderCardType.reveal) return null;
    final choice = _cards[_at - 1].$2;
    final pick = _picks[choice.id];
    if (pick == null) return null;
    final option = choice.options[pick];
    return 'You said: ${option[0].toLowerCase()}${option.substring(1)}.';
  }

  @override
  Widget build(BuildContext context) {
    final c = context.mx;
    final (chapter, card) = _cards[_at];
    final choice = card.type == LeaderCardType.choice;
    final tryIt = card.type == LeaderCardType.tryToday;
    final plain = !choice && !tryIt;
    final height = MediaQuery.sizeOf(context).height;
    final share = choice
        ? 0.46
        : card.take != null
        ? 0.52
        : 0.66;
    return Scaffold(
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        // The arrows are the screen reader's way through.
        excludeFromSemantics: true,
        onTap: plain ? () => _go(_at + 1) : null,
        onHorizontalDragEnd: (d) {
          final v = d.primaryVelocity ?? 0;
          if (v < -200 && !choice) _go(_at + 1);
          if (v > 200) _go(_at - 1);
        },
        child: Stack(
          fit: StackFit.expand,
          children: [
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              height: math.max(200, height * share),
              child: _Picture(card.image),
            ),
            SafeArea(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _header(chapter),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (_, box) => SingleChildScrollView(
                        child: ConstrainedBox(
                          constraints: BoxConstraints(minHeight: box.maxHeight),
                          child: Align(
                            alignment: Alignment.bottomCenter,
                            child: _words(card),
                          ),
                        ),
                      ),
                    ),
                  ),
                  ColoredBox(
                    color: c.bg,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
                      child: tryIt
                          ? _tryButton(card)
                          : choice
                          ? const SizedBox(height: 52)
                          : _turns(card),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _header(LeaderChapter chapter) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 10, 16, 0),
    child: Column(
      children: [
        Semantics(
          container: true,
          label: 'Card ${_at + 1} of ${_cards.length}',
          child: Padding(
            padding: const EdgeInsets.only(right: 4),
            child: Row(
              spacing: 5,
              children: [
                for (var i = 0; i < _cards.length; i++)
                  Expanded(
                    child: AnimatedContainer(
                      duration: MxMotion.reduced(context)
                          ? Duration.zero
                          : const Duration(milliseconds: 300),
                      height: 4,
                      decoration: BoxDecoration(
                        color: i <= _at
                            ? MxFixed.ring
                            : MxFixed.textOnArt.withValues(alpha: 0.35),
                        borderRadius: BorderRadius.circular(MxRadius.bar),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        Row(
          spacing: 8,
          children: [
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  constraints: const BoxConstraints(minHeight: 38),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 15,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: MxFixed.feedActionBg,
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    chapter.name,
                    style: MxText.hint.copyWith(color: MxFixed.textOnArt),
                  ),
                ),
              ),
            ),
            RoundButton(
              icon: MxIcons.x,
              label: 'Close',
              fill: MxFixed.feedActionBg,
              color: MxFixed.textOnArt,
              onPressed: _close,
            ),
          ],
        ),
      ],
    ),
  );

  /// The card's words, fading up as each card arrives. Their own backing
  /// keeps them readable when large text pushes them up over the picture.
  Widget _words(LeaderCard card) {
    final c = context.mx;
    final said = _said();
    final body = [?said, if (card.body.isNotEmpty) card.body].join(' ');
    final take = card.take;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: const [0, 0.18],
          colors: [c.bg.withValues(alpha: 0), c.bg],
        ),
      ),
      child: PlayOnce(
        key: ValueKey(card.id),
        duration: const Duration(milliseconds: 350),
        builder: (_, t, child) => Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, 12 * (1 - t)),
            child: child,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 36, 20, 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (card.big case final big?) ...[
                Text(
                  big,
                  style: MxText.heroTitle.copyWith(
                    letterSpacing: 0,
                    height: 1,
                    color: c.accentOnLight,
                  ),
                ),
                const SizedBox(height: 10),
              ],
              Semantics(
                header: true,
                child: Text(
                  card.title,
                  style: MxText.question.copyWith(fontSize: 27, color: c.text),
                ),
              ),
              if (body.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(
                  body,
                  style: MxText.bodyL.copyWith(fontSize: 17, color: c.text),
                ),
              ],
              if (card.type == LeaderCardType.choice) ...[
                const SizedBox(height: 20),
                for (final (i, option) in card.options.indexed)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _Option(
                      text: option,
                      onTap: () {
                        _picks[card.id] = i;
                        _go(_at + 1);
                      },
                    ),
                  ),
              ],
              if (take != null) ...[
                const SizedBox(height: 18),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 15,
                  ),
                  decoration: BoxDecoration(
                    color: c.surface,
                    borderRadius: BorderRadius.circular(MxRadius.card),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        card.type == LeaderCardType.tryToday
                            ? 'Try today'
                            : 'Our take',
                        style: MxText.sub.copyWith(color: c.textMuted),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        take,
                        style: MxText.rowTitleL.copyWith(
                          fontWeight: FontWeight.w600,
                          height: 1.4,
                          color: c.text,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  /// Where the fact is from, and the two arrows.
  Widget _turns(LeaderCard card) {
    final c = context.mx;
    final lesson = card.lesson;
    return Row(
      spacing: 10,
      children: [
        Expanded(
          child: lesson == null
              ? const SizedBox.shrink()
              : Align(
                  alignment: Alignment.centerLeft,
                  child: MxPressable(
                    onPressed: () =>
                        showSourceSheet(context, widget.leader.sources),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        minHeight: MxSpace.minTouch,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          spacing: 8,
                          children: [
                            MxIcon(MxIcons.info, size: 17, color: c.textMuted),
                            Flexible(
                              child: Text(
                                card.also == null
                                    ? 'From lesson ${lesson.index}'
                                    : 'From lessons ${lesson.index} and ${card.also!.index}',
                                style: MxText.hint.copyWith(
                                  fontWeight: FontWeight.w500,
                                  color: c.textMuted,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
        ),
        RoundButton(
          icon: MxIcons.chevronLeft,
          label: 'Previous',
          diameter: 52,
          fill: c.surfaceRaised,
          onPressed: () => _go(_at - 1),
        ),
        RoundButton(
          icon: MxIcons.chevronRight,
          label: 'Next',
          diameter: 52,
          fill: c.surfaceRaised,
          onPressed: () => _go(_at + 1),
        ),
      ],
    );
  }

  /// Saves the habit once; after that the button leads on.
  Widget _tryButton(LeaderCard card) {
    final key = '${widget.leader.id}.${card.id}';
    final habits = ref.watch(recordsProvider(RecordKind.habit)).value;
    if (habits != null && habits.any((h) => h.key == key)) {
      return SecondaryButton(
        label: 'Saved to your playbook',
        height: 56,
        onPressed: () => _go(_at + 1),
      );
    }
    return PrimaryButton(
      label: "I'll try it today",
      // Until the habits have loaded, a tap could overwrite a saved one.
      onPressed: habits == null
          ? null
          : () => ref.read(recordStoreProvider).put(RecordKind.habit, key, {
              'status': 'new',
              'note': '',
            }),
    );
  }
}

/// The card's picture, drifting closer once. The same picture on the next
/// card stays where it is.
class _Picture extends StatelessWidget {
  const _Picture(this.image);

  final String image;

  @override
  Widget build(BuildContext context) {
    final bg = context.mx.bg;
    return Stack(
      fit: StackFit.expand,
      children: [
        ClipRect(
          child: PlayOnce(
            key: ValueKey(image),
            duration: const Duration(seconds: 7),
            curve: Curves.easeOut,
            child: StoryImage(image),
            builder: (_, t, child) =>
                Transform.scale(scale: 1.08 - 0.08 * t, child: child),
          ),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: const [0, 0.28, 0.62, 0.99],
              colors: [
                MxFixed.scrimA(0.42),
                MxFixed.scrimA(0),
                bg.withValues(alpha: 0),
                bg,
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _Option extends StatelessWidget {
  const _Option({required this.text, required this.onTap});

  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.mx;
    final radius = BorderRadius.circular(MxRadius.card);
    return MxPressable(
      onPressed: onTap,
      fill: c.surface,
      overlay: c.text.withValues(alpha: 0.08),
      borderRadius: radius,
      child: Container(
        constraints: const BoxConstraints(minHeight: 58),
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.fromLTRB(18, 10, 18, 13),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: c.surfaceRaised, width: 5)),
        ),
        child: Text(
          text,
          style: MxText.rowTitle.copyWith(
            fontWeight: FontWeight.w600,
            height: 1.35,
            color: c.text,
          ),
        ),
      ),
    );
  }
}
