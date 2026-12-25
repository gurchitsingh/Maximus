// The state of one leader's chat. It behaves as the topic chat does
// (features/chat/chat_controller.dart) and uses its ChatState and notices.
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/api/api_error.dart';
import '../../data/sync/sync_providers.dart';
import '../auth/auth_controller.dart';
import '../chat/chat_controller.dart';
import 'leader_chat_api.dart';

final leaderChatControllerProvider =
    NotifierProvider.family<LeaderChatController, ChatState, String>(
      LeaderChatController.new,
    );

class LeaderChatController extends Notifier<ChatState> {
  LeaderChatController(this.leaderId);

  final String leaderId;

  Timer? _unblock;
  int _local = 0;

  /// Raised by a load, a clear and an account change, so a slow reply to an
  /// older request cannot land in newer state.
  int _epoch = 0;

  LeaderChatApi get _api => ref.read(leaderChatApiProvider);

  @override
  ChatState build() {
    // Another account must never see this one's chat.
    ref.watch(currentUserProvider.select((u) => u?.id));
    final net = ref.read(connectivityProvider).listen(_onConnectivity);
    ref.onDispose(() {
      _epoch++;
      _unblock?.cancel();
      unawaited(net.cancel());
    });
    return const ChatState();
  }

  void _onConnectivity(bool online) {
    final notice = state.notice;
    if (!online) {
      if (notice == ChatNotice.none || notice == ChatNotice.failed) {
        state = state.copyWith(notice: ChatNotice.offline);
      }
    } else if (notice == ChatNotice.offline) {
      state = state.copyWith(notice: ChatNotice.none);
      if (!state.sending) unawaited(load());
    }
  }

  /// Fetches the history; what is on screen stays there meanwhile.
  Future<void> load() async {
    if (state.sending) return;
    final epoch = ++_epoch;
    state = state.copyWith(loading: state.messages.isEmpty);
    try {
      final messages = await _api.history(leaderId);
      if (epoch != _epoch) return;
      final cleared =
          state.notice == ChatNotice.offline ||
          state.notice == ChatNotice.failed;
      state = state.copyWith(
        messages: messages,
        loading: false,
        notice: cleared ? ChatNotice.none : null,
      );
    } on ApiException catch (e) {
      if (epoch != _epoch) return;
      state = state.copyWith(loading: false, notice: _noticeFor(e));
    }
  }

  /// A failure keeps the words in [ChatState.failedText] and leaves no
  /// message behind, as the server stores nothing then.
  Future<void> send(String text) async {
    final q = text.trim();
    if (q.isEmpty || q.length > 500 || !state.canSend) return;
    final mine = LeaderMessage(
      id: 'local-${_local++}',
      fromUser: true,
      text: q,
    );
    // A history still loading would replace this message: drop it.
    final epoch = ++_epoch;
    state = state.copyWith(
      messages: [...state.messages, mine],
      loading: false,
      sending: true,
      notice: ChatNotice.none,
      failedText: null,
    );
    try {
      final reply = await _api.send(leaderId, q);
      if (epoch != _epoch) return;
      state = state.copyWith(
        messages: [...state.messages, reply],
        sending: false,
      );
    } on ApiException catch (e) {
      if (epoch != _epoch) return;
      _fail(e, mine);
    }
  }

  void _fail(ApiException e, LeaderMessage mine) {
    final notice = _noticeFor(e);
    final wait = switch (notice) {
      ChatNotice.rateLimited => Duration(seconds: e.retryAfterS ?? 30),
      ChatNotice.resting => Duration(seconds: e.retryAfterS ?? 300),
      _ => null,
    };
    state = state.copyWith(
      messages: [
        for (final m in state.messages)
          if (m.id != mine.id) m,
      ],
      sending: false,
      notice: notice,
      failedText: mine.text,
      blockedUntil: wait == null ? null : DateTime.now().add(wait),
    );
    _unblock?.cancel();
    if (wait != null) {
      _unblock = Timer(wait, () => state = state.copyWith(blockedUntil: null));
    }
  }

  /// "Try again": sends the message that failed, or loads the history.
  Future<void> retry() async {
    if (state.blockedUntil != null || state.sending) return;
    final text = state.failedText;
    state = state.copyWith(notice: ChatNotice.none);
    await (text == null ? load() : send(text));
  }

  /// Deletes the chat on the server, then here. False when that failed.
  Future<bool> clear() async {
    try {
      await _api.clear(leaderId);
    } on ApiException catch (e) {
      state = state.copyWith(notice: _noticeFor(e), failedText: null);
      return false;
    }
    _epoch++;
    state = const ChatState(loading: false);
    return true;
  }

  static ChatNotice _noticeFor(ApiException e) {
    if (e.isOffline) return ChatNotice.offline;
    if (e.status == 401) return ChatNotice.signedOut;
    return switch (e.code) {
      'chat_daily_cap' => ChatNotice.dailyCap,
      'chat_resting' => ChatNotice.resting,
      'rate_limited' => ChatNotice.rateLimited,
      _ => ChatNotice.failed,
    };
  }
}
