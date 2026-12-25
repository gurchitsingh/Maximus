// The leader chat endpoints (docs/LEADERS_CONTRACT.md 3). The history lives
// with the topic chats on the server, under the title id `leader-<id>`.
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:meta/meta.dart';

import '../../data/api/api_client.dart';
import '../../data/api/api_error.dart';
import '../../data/providers.dart';
import '../chat/chat_models.dart';

/// A chat message with what only a leader chat has.
@immutable
class LeaderMessage extends ChatMessage {
  const LeaderMessage({
    required super.id,
    required super.fromUser,
    required super.text,
    super.outOfScope,
    this.help = false,
    this.chapters = const [],
  });

  /// One element of `GET /v1/me/chat/leader-<id>`.
  factory LeaderMessage.fromHistory(Map<String, dynamic> json) {
    final refs = json['lesson_refs'];
    return LeaderMessage(
      id: json['id'] as String,
      fromUser: json['role'] == 'user',
      text: json['text'] as String,
      outOfScope: json['kind'] == 'out_of_scope',
      help: json['kind'] == 'help',
      chapters: [
        if (refs is List)
          for (final r in refs)
            if (r is Map && r['chapter'] is String) r['chapter'] as String,
      ],
    );
  }

  /// The 200 body of `POST /v1/leaders/{id}/chat`.
  factory LeaderMessage.fromReply(Map<String, dynamic> json) {
    final kind = json['kind'];
    final text = json['text'];
    if (!const {'answer', 'out_of_scope', 'help'}.contains(kind) ||
        text is! String) {
      throw const ApiException(code: ApiException.badResponse);
    }
    final refs = json['chapter_refs'];
    return LeaderMessage(
      id: json['message_id'] as String? ?? 'reply',
      fromUser: false,
      text: text,
      outOfScope: kind == 'out_of_scope',
      help: kind == 'help',
      chapters: [
        if (refs is List)
          for (final r in refs)
            if (r is String) r,
      ],
    );
  }

  /// Someone may be in danger: the server's own words, not the leader's.
  final bool help;

  /// Chapter ids the answer comes from: `who`, `rise`, `keep`...
  final List<String> chapters;
}

abstract class LeaderChatApi {
  /// The newest page of the history, oldest first.
  Future<List<LeaderMessage>> history(String leaderId);

  /// Sends one message. Throws [ApiException] on any failure.
  Future<LeaderMessage> send(String leaderId, String message);

  /// Deletes the history on the server.
  Future<void> clear(String leaderId);
}

class HttpLeaderChatApi implements LeaderChatApi {
  HttpLeaderChatApi(this._client);

  final ApiClient _client;

  static String _history(String id) =>
      '/v1/me/chat/${Uri.encodeComponent('leader-$id')}';

  static T _parse<T>(T Function() parse) {
    try {
      return parse();
    } on ApiException {
      rethrow;
    } on Object {
      throw const ApiException(code: ApiException.badResponse);
    }
  }

  @override
  Future<List<LeaderMessage>> history(String leaderId) async {
    final r = await _client.get(_history(leaderId), query: {'limit': '100'});
    return _parse(
      () => [
        for (final m
            in (jsonDecode((r as ApiBody).body)
                    as Map<String, dynamic>)['messages']
                as List)
          LeaderMessage.fromHistory(m as Map<String, dynamic>),
      ],
    );
  }

  @override
  Future<LeaderMessage> send(String leaderId, String message) async {
    final json = await _client.send(
      'POST',
      '/v1/leaders/${Uri.encodeComponent(leaderId)}/chat',
      body: {'message': message},
    );
    return _parse(() => LeaderMessage.fromReply(json!));
  }

  @override
  Future<void> clear(String leaderId) async {
    await _client.send('DELETE', _history(leaderId));
  }
}

final leaderChatApiProvider = Provider<LeaderChatApi>(
  (ref) => HttpLeaderChatApi(ref.watch(apiClientProvider)),
);
