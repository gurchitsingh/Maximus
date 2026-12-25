// The parts of the leader chat (picture 11): bubbles, the help card, typing
// dots, chips, the text field, and one card per way the server can say no.
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../../core/widgets/widgets.dart';
import '../chat/chat_controller.dart';
import 'leader_chat_api.dart';

const _round = Radius.circular(22);
const _tail = Radius.circular(6);

/// A bubble slides in once, and just appears with reduce motion.
Widget _enter(BuildContext context, Widget child) =>
    MxMotion.reduced(context) ? child : Enter(rise: 12, child: child);

class LeaderBubble extends StatelessWidget {
  const LeaderBubble({
    super.key,
    required this.speaker,
    required this.message,
    this.chapters = const [],
  });

  /// Who answers, for screen readers.
  final String speaker;
  final LeaderMessage message;
  final List<({int number, VoidCallback open})> chapters;

  @override
  Widget build(BuildContext context) {
    final c = context.mx;
    final mine = message.fromUser;
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: mine ? 280 : 306),
        child: _enter(
          context,
          Semantics(
            container: true,
            label: mine ? 'You said' : '$speaker said',
            child: Container(
              padding: EdgeInsets.fromLTRB(
                18,
                mine ? 14 : 15,
                18,
                mine
                    ? 14
                    : chapters.isEmpty
                    ? 15
                    : 3,
              ),
              decoration: BoxDecoration(
                color: mine ? c.accent : c.surface,
                borderRadius: BorderRadius.only(
                  topLeft: _round,
                  topRight: _round,
                  bottomLeft: mine ? _round : _tail,
                  bottomRight: mine ? _tail : _round,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    message.text,
                    style: MxText.bodyL.copyWith(
                      height: mine ? null : 1.52,
                      fontWeight: mine ? FontWeight.w600 : null,
                      color: mine ? c.onAccent : c.text,
                    ),
                  ),
                  if (chapters.isNotEmpty)
                    Wrap(
                      spacing: 16,
                      children: [
                        for (final ch in chapters)
                          _ChapterLink(number: ch.number, onTap: ch.open),
                      ],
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

/// "Chapter 1": opens the chapter the answer comes from.
class _ChapterLink extends StatelessWidget {
  const _ChapterLink({required this.number, required this.onTap});

  final int number;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.mx;
    return MxPressable(
      onPressed: onTap,
      semanticLabel: 'Open chapter $number',
      borderRadius: BorderRadius.circular(8),
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minHeight: MxSpace.minTouch,
          minWidth: MxSpace.minTouch,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 7,
          children: [
            MxIcon(MxIcons.book, size: 16, color: c.textMuted),
            Flexible(
              child: Text(
                'Chapter $number',
                style: MxText.sub.copyWith(
                  fontWeight: FontWeight.w500,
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

/// Someone may be in danger. The app speaks here, not the leader: full
/// width, outlined, no bubble tail and no portrait.
class HelpCard extends StatelessWidget {
  const HelpCard({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final c = context.mx;
    return Semantics(
      container: true,
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: c.successContainer,
          borderRadius: BorderRadius.circular(MxRadius.card),
          border: Border.all(color: c.success),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              spacing: 10,
              children: [
                MxIcon(MxIcons.heart, size: 22, color: c.success),
                Expanded(
                  child: Text(
                    'You are not alone',
                    style: MxText.section.copyWith(color: c.text),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              text,
              style: MxText.bodyL.copyWith(height: 1.55, color: c.text),
            ),
          ],
        ),
      ),
    );
  }
}

class TypingDots extends StatefulWidget {
  const TypingDots({super.key});

  @override
  State<TypingDots> createState() => _TypingDotsState();
}

class _TypingDotsState extends State<TypingDots>
    with SingleTickerProviderStateMixin {
  late final _a = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 1),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MxMotion.reduced(context)) {
      _a.stop();
      _a.value = 0.5;
    } else if (!_a.isAnimating) {
      _a.repeat();
    }
  }

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  double _pulse(int i) {
    final t = (_a.value - i * 0.15) % 1.0;
    return t < 0.5 ? t * 2 : (1 - t) * 2;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.mx;
    return Align(
      alignment: Alignment.centerLeft,
      child: Semantics(
        liveRegion: true,
        label: 'Chat is typing',
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: const BorderRadius.only(
              topLeft: _round,
              topRight: _round,
              bottomLeft: _tail,
              bottomRight: _round,
            ),
          ),
          child: AnimatedBuilder(
            animation: _a,
            builder: (_, _) => Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 6,
              children: [
                for (var i = 0; i < 3; i++)
                  Opacity(
                    opacity: 0.35 + 0.65 * _pulse(i),
                    child: Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: c.textMuted,
                        shape: BoxShape.circle,
                      ),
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

/// The problems from the leaders index, over the text field.
class ProblemChips extends StatelessWidget {
  const ProblemChips({super.key, required this.problems, required this.onTap});

  final List<String> problems;

  /// Null while the chat cannot send.
  final ValueChanged<String>? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.mx;
    return Opacity(
      opacity: onTap == null ? 0.4 : 1,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
        child: Row(
          spacing: 8,
          children: [
            for (final p in problems)
              MxPressable(
                onPressed: onTap == null ? null : () => onTap!(p),
                fill: c.surface,
                overlay: c.text.withValues(alpha: 0.08),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: MxSpace.minTouch,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Center(
                      widthFactor: 1,
                      child: Text(
                        p,
                        style: MxText.hint.copyWith(
                          fontWeight: FontWeight.w500,
                          color: c.text,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class LeaderComposer extends StatelessWidget {
  const LeaderComposer({
    super.key,
    required this.controller,
    required this.label,
    required this.enabled,
    required this.offline,
    required this.onSend,
  });

  final TextEditingController controller;

  /// For screen readers.
  final String label;
  final bool enabled;
  final bool offline;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    final c = context.mx;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Opacity(
        opacity: enabled ? 1 : 0.4,
        child: Container(
          constraints: const BoxConstraints(minHeight: 56),
          padding: const EdgeInsets.fromLTRB(20, 4, 5, 4),
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: BorderRadius.circular(28),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            spacing: 8,
            children: [
              Expanded(
                child: Semantics(
                  label: label,
                  child: TextField(
                    controller: controller,
                    enabled: enabled,
                    minLines: 1,
                    maxLines: 4,
                    maxLength: 500,
                    maxLengthEnforcement: MaxLengthEnforcement.enforced,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => onSend(),
                    style: MxText.input.copyWith(
                      fontWeight: FontWeight.w500,
                      height: 1.3,
                      color: c.text,
                    ),
                    decoration: InputDecoration(
                      counterText: '',
                      border: InputBorder.none,
                      hintText: offline
                          ? 'Chat needs internet'
                          : "What's bothering you?",
                      hintStyle: MxText.input.copyWith(
                        height: 1.3,
                        color: c.textMuted,
                      ),
                    ),
                  ),
                ),
              ),
              ValueListenableBuilder(
                valueListenable: controller,
                builder: (_, v, _) => RotatedBox(
                  quarterTurns: 3, // the arrow points up
                  child: RoundButton(
                    icon: MxIcons.arrowRight,
                    label: 'Send',
                    fill: c.accent,
                    color: c.onAccent,
                    onPressed: enabled && v.text.trim().isNotEmpty
                        ? onSend
                        : null,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Same words as the topic chat's cards.
class LeaderChatNotice extends StatelessWidget {
  const LeaderChatNotice({
    super.key,
    required this.notice,
    required this.ready,
    required this.onRetry,
    required this.onSignIn,
    required this.onBack,
  });

  final ChatNotice notice;

  /// The wait the server asked for is over.
  final bool ready;
  final VoidCallback onRetry;
  final VoidCallback onSignIn;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final c = context.mx;
    final (icon, title, body, action, run) = switch (notice) {
      ChatNotice.offline => (
        MxIcons.wifiOff,
        'Chat needs internet',
        'Connect to the internet and ask again. Your chapters still work.',
        'Try again',
        onRetry,
      ),
      ChatNotice.signedOut => (
        MxIcons.chat,
        'Please sign in again',
        'Your session ended. Sign in to keep chatting.',
        'Sign in',
        onSignIn,
      ),
      ChatNotice.dailyCap => (
        MxIcons.moon,
        'Chat is resting',
        'It has answered a lot today. Back tomorrow.',
        'Go back',
        onBack,
      ),
      ChatNotice.resting => (
        MxIcons.moon,
        'Chat is resting',
        'It needs a short break. Try again in a few minutes.',
        'Try again',
        ready ? onRetry : null,
      ),
      ChatNotice.rateLimited => (
        MxIcons.minus,
        'One moment',
        'Too many questions in a row. Wait a few seconds.',
        'Try again',
        ready ? onRetry : null,
      ),
      ChatNotice.failed || ChatNotice.none => (
        MxIcons.quiz,
        'Something went wrong',
        'Your message was not sent or the chat did not load.',
        'Try again',
        onRetry,
      ),
    };
    return Semantics(
      liveRegion: true,
      container: true,
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: BorderRadius.circular(MxRadius.card),
          border: Border.all(color: c.divider, width: 2),
        ),
        child: Column(
          children: [
            MxIcon(icon, size: 32, color: c.text),
            const SizedBox(height: 12),
            Text(
              title,
              textAlign: TextAlign.center,
              style: MxText.cardTitle.copyWith(color: c.text),
            ),
            const SizedBox(height: 8),
            Text(
              body,
              textAlign: TextAlign.center,
              style: MxText.body.copyWith(color: c.textMuted),
            ),
            const SizedBox(height: 16),
            Opacity(
              opacity: run == null ? 0.4 : 1,
              child: SecondaryButton(label: action, onPressed: run),
            ),
          ],
        ),
      ),
    );
  }
}

/// True when the person chose to delete the chat.
Future<bool> confirmClearLeaderChat(BuildContext context, String name) async =>
    await showDialog<bool>(
      context: context,
      barrierColor: MxFixed.sheetBackdrop,
      builder: (ctx) {
        final c = ctx.mx;
        return Dialog(
          backgroundColor: c.surface,
          insetPadding: const EdgeInsets.symmetric(horizontal: 24),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(MxRadius.sheet),
            side: BorderSide(color: c.divider),
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Clear this chat?',
                  style: MxText.emptyTitle.copyWith(color: c.text),
                ),
                const SizedBox(height: 10),
                Text(
                  'This deletes your messages and the answers about $name '
                  'from your account. It cannot be undone.',
                  style: MxText.body.copyWith(color: c.textMuted),
                ),
                const SizedBox(height: 20),
                SecondaryButton(
                  label: 'Keep chat',
                  onPressed: () => Navigator.of(ctx).pop(false),
                ),
                const SizedBox(height: 10),
                MxPressable(
                  onPressed: () => Navigator.of(ctx).pop(true),
                  fill: c.error,
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 52),
                    alignment: Alignment.center,
                    child: Text(
                      'Clear chat',
                      style: MxText.buttonM.copyWith(color: c.bg),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    ) ??
    false;
