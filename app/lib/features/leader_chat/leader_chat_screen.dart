// Chat with a leader (docs/LEADERS_CONTRACT.md 3, picture 11). It opens
// after all five chapters; until then it shows what is left. When the
// leader's voice is `max`, Max answers about them and is the face here.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/router.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../../core/widgets/widgets.dart';
import '../../data/models/leader.dart';
import '../../data/records/record_store.dart';
import '../../data/repositories/story_repository.dart';
import '../chat/chat_controller.dart';
import '../chat/chat_models.dart' show chatRetentionNote;
import '../shared/story_image.dart';
import 'leader_chat_api.dart';
import 'leader_chat_controller.dart';
import 'leader_chat_widgets.dart';

class LeaderChatScreen extends ConsumerWidget {
  const LeaderChatScreen({super.key, required this.leaderId});

  final String leaderId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final leader = ref.watch(leaderProvider(leaderId));
    final records = ref.watch(recordsProvider(RecordKind.chapter));
    final summary = ref.watch(leadersIndexProvider).value?.leader(leaderId);

    final Widget body;
    if (leader.value case final l?) {
      if (records.value case final done?) {
        final keys = {for (final r in done) r.key};
        final left = [
          for (final (i, ch) in l.chapters.indexed)
            if (!keys.contains('${l.id}.${ch.id}'))
              (number: i + 1, chapter: ch),
        ];
        body = left.isEmpty ? _Chat(leader: l) : _Locked(leader: l, left: left);
      } else if (records.hasError) {
        body = _Plain(
          child: ErrorState(
            onRetry: () => ref.invalidate(recordsProvider(RecordKind.chapter)),
          ),
        );
      } else {
        body = const _Plain(child: LoadingState());
      }
    } else if (summary != null && !summary.ready) {
      body = _Plain(
        child: EmptyState(
          title: 'Coming soon',
          body: 'The story of ${summary.name} is not ready yet.',
        ),
      );
    } else if (leader.hasError && !leader.isLoading) {
      body = _Plain(
        child: ErrorState(
          onRetry: () => ref.invalidate(leaderProvider(leaderId)),
        ),
      );
    } else {
      body = const _Plain(child: LoadingState());
    }
    return Scaffold(body: SafeArea(child: body));
  }
}

/// Only a way back over [child].
class _Plain extends StatelessWidget {
  const _Plain({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      const MxPushedTopBar(title: 'Ask a leader'),
      Expanded(child: child),
    ],
  );
}

bool _isMax(Leader l) => l.voice != 'leader';

/// "her" when the leader's own chapters say "she".
String _their(Leader l) =>
    l.chapters.any((c) => RegExp(r'\b[Ss]he\b').hasMatch(c.name))
    ? 'her'
    : 'his';

/// Back, the face, the name, and always what this is.
class _Header extends StatelessWidget {
  const _Header({required this.leader});

  final Leader leader;

  @override
  Widget build(BuildContext context) {
    final c = context.mx;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      child: Row(
        spacing: 12,
        children: [
          RoundButton(
            icon: MxIcons.chevronLeft,
            label: 'Back',
            onPressed: () => Navigator.of(context).maybePop(),
          ),
          if (_isMax(leader))
            const Max(MaxPose.point, height: 48)
          else
            ClipRRect(
              borderRadius: BorderRadius.circular(13),
              child: SizedBox.square(
                dimension: 44,
                child: StoryImage('leader:${leader.id}'),
              ),
            ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    _isMax(leader) ? 'Max on ${leader.name}' : leader.name,
                    style: MxText.rowTitleL.copyWith(color: c.text),
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  'AI, based on ${_their(leader)} real life',
                  style: MxText.sub.copyWith(
                    fontWeight: FontWeight.w400,
                    color: c.textMuted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Before all five chapters are done: what is left, each a link.
class _Locked extends StatelessWidget {
  const _Locked({required this.leader, required this.left});

  final Leader leader;
  final List<({int number, LeaderChapter chapter})> left;

  @override
  Widget build(BuildContext context) {
    final c = context.mx;
    void open(LeaderChapter ch) => context.push(
      AppRoute.leaderChapter.location({
        'leaderId': leader.id,
        'chapterId': ch.id,
      }),
    );
    final first = left.first;
    return Column(
      children: [
        _Header(leader: leader),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
            children: [
              Text(
                left.length == 1
                    ? 'One chapter left'
                    : '${left.length} chapters left',
                style: MxText.emptyTitle.copyWith(color: c.text),
              ),
              const SizedBox(height: 8),
              Text(
                'This chat opens when you have finished all '
                '${leader.chapters.length} chapters.',
                style: MxText.bodyL.copyWith(color: c.textMuted),
              ),
              const SizedBox(height: 20),
              for (final l in left)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: MxPressable(
                    onPressed: () => open(l.chapter),
                    fill: c.surface,
                    overlay: c.text.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(MxRadius.resume),
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 66),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 10,
                      ),
                      child: Row(
                        spacing: 12,
                        children: [
                          Expanded(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Chapter ${l.number}',
                                  style: MxText.sub.copyWith(
                                    color: c.textMuted,
                                  ),
                                ),
                                Text(
                                  l.chapter.name,
                                  style: MxText.rowTitleL.copyWith(
                                    color: c.text,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          MxIcon(
                            MxIcons.chevronRight,
                            size: 18,
                            color: c.textMuted,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
          child: PrimaryButton(
            label: 'Go to chapter ${first.number}',
            onPressed: () => open(first.chapter),
          ),
        ),
      ],
    );
  }
}

class _Chat extends ConsumerStatefulWidget {
  const _Chat({required this.leader});

  final Leader leader;

  @override
  ConsumerState<_Chat> createState() => _ChatState();
}

class _ChatState extends ConsumerState<_Chat> {
  final _text = TextEditingController();
  final _scroll = ScrollController();

  Leader get _leader => widget.leader;
  LeaderChatController get _chat =>
      ref.read(leaderChatControllerProvider(_leader.id).notifier);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _chat.load();
    });
  }

  @override
  void dispose() {
    _text.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _send(String text) {
    if (text.trim().isEmpty) return;
    _text.clear();
    _chat.send(text);
  }

  void _toBottom() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (_scroll.hasClients) _scroll.jumpTo(_scroll.position.maxScrollExtent);
  });

  Future<void> _clear() async {
    final ok = await confirmClearLeaderChat(context, _leader.name);
    if (ok && mounted) await _chat.clear();
  }

  @override
  Widget build(BuildContext context) {
    final provider = leaderChatControllerProvider(_leader.id);
    final s = ref.watch(provider);
    final messages = s.messages.cast<LeaderMessage>();
    final asked = {
      for (final m in messages)
        if (m.fromUser) m.text,
    };
    final chips = [
      for (final p
          in ref.watch(leadersIndexProvider).value?.problems ??
              const <LeaderProblem>[])
        if (!asked.contains(p.text)) p.text,
    ];

    ref.listen(provider, (prev, next) {
      if (prev?.messages.length != next.messages.length ||
          prev?.sending != next.sending ||
          prev?.notice != next.notice) {
        _toBottom();
      }
      // The words that did not go through come back to the text field.
      final failed = next.failedText;
      if (failed != null && failed != prev?.failedText) {
        _text.value = TextEditingValue(
          text: failed,
          selection: TextSelection.collapsed(offset: failed.length),
        );
      }
    });

    return Column(
      children: [
        _Header(leader: _leader),
        Expanded(
          child: s.loading && messages.isEmpty
              ? const LoadingState()
              : SingleChildScrollView(
                  controller: _scroll,
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 14,
                    children: [
                      if (messages.isNotEmpty)
                        _Kept(onClear: s.sending ? null : _clear),
                      LeaderBubble(
                        speaker: _isMax(_leader) ? 'Max' : _leader.name,
                        message: LeaderMessage(
                          id: 'greeting',
                          fromUser: false,
                          text:
                              'You know ${_isMax(_leader) ? _their(_leader) : 'my'} '
                              'story now. What is troubling you?',
                        ),
                      ),
                      for (final m in messages)
                        if (m.help)
                          HelpCard(key: ValueKey(m.id), text: m.text)
                        else
                          LeaderBubble(
                            key: ValueKey(m.id),
                            speaker: _isMax(_leader) ? 'Max' : _leader.name,
                            message: m,
                            chapters: [
                              for (final (i, ch) in _leader.chapters.indexed)
                                if (m.chapters.contains(ch.id))
                                  (
                                    number: i + 1,
                                    open: () => context.push(
                                      AppRoute.leaderChapter.location({
                                        'leaderId': _leader.id,
                                        'chapterId': ch.id,
                                      }),
                                    ),
                                  ),
                            ],
                          ),
                      if (s.sending) const TypingDots(),
                      if (s.notice != ChatNotice.none)
                        LeaderChatNotice(
                          notice: s.notice,
                          ready: s.blockedUntil == null,
                          onRetry: () {
                            // Words typed since the failure stay.
                            if (_text.text == s.failedText) _text.clear();
                            _chat.retry();
                          },
                          onSignIn: () =>
                              context.go(AppRoute.signIn.location()),
                          onBack: () => Navigator.of(context).maybePop(),
                        ),
                    ],
                  ),
                ),
        ),
        if (chips.isNotEmpty)
          ProblemChips(problems: chips, onTap: s.canSend ? _send : null),
        LeaderComposer(
          controller: _text,
          label: _isMax(_leader)
              ? 'Tell Max your problem'
              : 'Tell ${_leader.name} your problem',
          enabled: s.canSend,
          offline: s.notice == ChatNotice.offline,
          onSend: () => _send(_text.text),
        ),
      ],
    );
  }
}

/// How long the chat is kept, and a way to delete it now.
class _Kept extends StatelessWidget {
  const _Kept({required this.onClear});

  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) => Wrap(
    crossAxisAlignment: WrapCrossAlignment.center,
    spacing: 8,
    children: [
      Text(
        chatRetentionNote,
        style: MxText.caption.copyWith(color: context.mx.textMuted),
      ),
      if (onClear != null)
        MxTextButton(label: 'Clear this chat', onPressed: onClear!),
    ],
  );
}
