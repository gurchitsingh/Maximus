// The leader chat in the whole app with a fake LeaderChatApi: no network.
// The leaders are the real ones from backend/data.
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:maximus/app/app.dart';
import 'package:maximus/app/router.dart';
import 'package:maximus/core/widgets/widgets.dart';
import 'package:maximus/data/api/api_error.dart';
import 'package:maximus/data/records/record_store.dart';
import 'package:maximus/data/repositories/story_repository.dart';
import 'package:maximus/features/auth/auth_controller.dart';
import 'package:maximus/features/chat/chat_models.dart' show chatRetentionNote;
import 'package:maximus/features/leader_chat/leader_chat_api.dart';
import 'package:maximus/features/leader_chat/leader_chat_controller.dart';
import 'package:maximus/features/leader_chat/leader_chat_widgets.dart';
import 'package:maximus/features/shared/story_image.dart';

import '../../app_harness.dart';
import '../../fakes/fake_auth.dart';
import '../../fakes/fake_story_source.dart';
import '../../helpers.dart';

class FakeLeaderChatApi implements LeaderChatApi {
  List<LeaderMessage> stored = [];
  ApiException? historyError;
  ApiException? sendError;
  Completer<void>? gate;
  final sent = <String>[];
  int clears = 0;
  LeaderMessage reply = const LeaderMessage(
    id: 'r',
    fromUser: false,
    text: 'I put my effort into mathematics.',
    chapters: ['who'],
  );

  @override
  Future<List<LeaderMessage>> history(String leaderId) async {
    if (historyError != null) throw historyError!;
    return stored;
  }

  @override
  Future<LeaderMessage> send(String leaderId, String message) async {
    sent.add(message);
    if (gate != null) await gate!.future;
    if (sendError != null) throw sendError!;
    return reply;
  }

  @override
  Future<void> clear(String leaderId) async => clears++;
}

/// Napoleon's data with another voice and a woman's chapter names.
class _Story extends FakeStorySource {
  _Story({this.voice = 'leader', this.she = false});

  final String voice;
  final bool she;

  @override
  Future<String> storyJson(String path) async {
    final body = await super.storyJson(path);
    if (path != 'leaders/napoleon') return body;
    final j = jsonDecode(body) as Map<String, dynamic>;
    j['voice'] = voice;
    if (she) (j['chapters'] as List).first['name'] = 'Who she was';
    return jsonEncode(j);
  }
}

class _BrokenStory extends FakeStorySource {
  bool broken = true;

  @override
  Future<String> storyJson(String path) =>
      broken ? Future.error(StateError('down')) : super.storyJson(path);
}

const _chapters = ['who', 'rise', 'keep', 'overcome', 'yours'];

ProviderContainer _container(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(MaximusApp)));

String _path(WidgetTester tester) =>
    _container(tester).read(routerProvider).state.uri.path;

Future<AppHarness> _pump(
  WidgetTester tester,
  FakeLeaderChatApi? api, {
  List<String> done = _chapters,
  StorySource? story,
  String leader = 'napoleon',
  FakeAuthBackend? backend,
}) async {
  usePixel8(tester);
  final h = await AppHarness.pump(
    tester,
    backend: backend,
    overrides: [
      if (api != null) leaderChatApiProvider.overrideWithValue(api),
      storySourceProvider.overrideWithValue(story ?? FakeStorySource()),
    ],
  );
  final c = _container(tester);
  for (final ch in done) {
    await AppHarness.run(
      tester,
      () => c.read(recordStoreProvider).put(RecordKind.chapter, '$leader.$ch'),
    );
  }
  unawaited(c.read(routerProvider).push('/leaders/$leader/chat'));
  await AppHarness.settle(tester);
  return h;
}

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.tap(f);
  await AppHarness.settle(tester);
}

Future<void> _ask(WidgetTester tester, String q) async {
  await tester.enterText(find.byType(TextField), q);
  await tester.pump();
  await _tap(tester, find.bySemanticsLabel('Send'));
}

TextField _field(WidgetTester tester) =>
    tester.widget<TextField>(find.byType(TextField));

ApiException _http(int status, String code, {int? retry}) =>
    ApiException(code: code, status: status, retryAfterS: retry);

void main() {
  testWidgets('opens with who this is, a greeting and the problems', (
    tester,
  ) async {
    await _pump(tester, FakeLeaderChatApi());
    expect(find.text('Napoleon'), findsOneWidget);
    expect(find.text('AI, based on his real life'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (w) => w is StoryImage && w.reference == 'leader:napoleon',
      ),
      findsOneWidget,
    );
    expect(
      find.text('You know my story now. What is troubling you?'),
      findsOneWidget,
    );
    expect(find.text("What's bothering you?"), findsOneWidget);
    for (final p in _container(
      tester,
    ).read(leadersIndexProvider).value!.problems) {
      expect(find.text(p.text), findsOneWidget);
    }
    expect(find.text(chatRetentionNote), findsNothing);
  });

  testWidgets('a problem chip asks it, and the answer links its chapter', (
    tester,
  ) async {
    final api = FakeLeaderChatApi()..gate = Completer<void>();
    await _pump(tester, api);
    await _tap(tester, find.text('Someone disrespected me'));

    expect(api.sent, ['Someone disrespected me']);
    expect(find.bySemanticsLabel('Chat is typing'), findsOneWidget);
    expect(_field(tester).enabled, isFalse);
    // Asked: a bubble now, no longer a chip.
    expect(find.text('Someone disrespected me'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(ProblemChips),
        matching: find.text('Someone disrespected me'),
      ),
      findsNothing,
    );

    api.gate!.complete();
    await AppHarness.settle(tester);
    expect(find.bySemanticsLabel('Chat is typing'), findsNothing);
    expect(find.text('I put my effort into mathematics.'), findsOneWidget);
    expect(_field(tester).enabled, isTrue);
    expect(find.text(chatRetentionNote), findsOneWidget);

    await _tap(tester, find.text('Chapter 1'));
    expect(_path(tester), '/leaders/napoleon/chapter/who');
  });

  testWidgets('typed words are sent; an off-topic reply has no link', (
    tester,
  ) async {
    final api = FakeLeaderChatApi()
      ..reply = const LeaderMessage(
        id: 'r',
        fromUser: false,
        text: 'I can only answer from my own life.',
        outOfScope: true,
      );
    await _pump(tester, api);
    await _ask(tester, '  Who won the match?  ');
    expect(api.sent, ['Who won the match?']);
    expect(find.text('I can only answer from my own life.'), findsOneWidget);
    expect(find.textContaining('Chapter'), findsNothing);
    expect(_field(tester).controller!.text, '');
  });

  testWidgets('help is a calm card, not the leader', (tester) async {
    final api = FakeLeaderChatApi()
      ..reply = const LeaderMessage(
        id: 'r',
        fromUser: false,
        text: 'Please reach out to someone you trust now.',
        help: true,
      );
    await _pump(tester, api);
    await _ask(tester, 'I cannot go on');
    final card = find.byType(HelpCard);
    expect(card, findsOneWidget);
    expect(
      find.descendant(
        of: card,
        matching: find.text('Please reach out to someone you trust now.'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(of: card, matching: find.byType(Image)),
      findsNothing,
    );
    expect(find.descendant(of: card, matching: find.byType(Max)), findsNothing);
    expect(
      find.ancestor(of: card, matching: find.byType(LeaderBubble)),
      findsNothing,
    );
    expect(_field(tester).enabled, isTrue);
  });

  testWidgets('voice max: Max is the face and never says my story', (
    tester,
  ) async {
    await _pump(tester, FakeLeaderChatApi(), story: _Story(voice: 'max'));
    expect(find.text('Max on Napoleon'), findsOneWidget);
    expect(find.text('AI, based on his real life'), findsOneWidget);
    expect(find.byType(Max), findsOneWidget);
    expect(find.byType(StoryImage), findsNothing);
    expect(
      find.text('You know his story now. What is troubling you?'),
      findsOneWidget,
    );
  });

  testWidgets('says her where the chapters say she', (tester) async {
    await _pump(tester, FakeLeaderChatApi(), story: _Story(she: true));
    expect(find.text('AI, based on her real life'), findsOneWidget);
  });

  testWidgets('closed until all five chapters are done, with links', (
    tester,
  ) async {
    await _pump(tester, FakeLeaderChatApi(), done: ['who', 'rise', 'overcome']);
    expect(find.byType(TextField), findsNothing);
    expect(find.text('AI, based on his real life'), findsOneWidget);
    expect(find.text('2 chapters left'), findsOneWidget);
    expect(find.text('How he kept it'), findsOneWidget);
    expect(find.text('Make it yours'), findsOneWidget);
    expect(find.text('Who he was'), findsNothing);

    await _tap(tester, find.text('Make it yours'));
    expect(_path(tester), '/leaders/napoleon/chapter/yours');
    _container(tester).read(routerProvider).pop();
    await AppHarness.settle(tester);
    await _tap(tester, find.text('Go to chapter 3'));
    expect(_path(tester), '/leaders/napoleon/chapter/keep');
    _container(tester).read(routerProvider).pop();
    await AppHarness.settle(tester);

    // The last ones get done: the chat opens by itself.
    final store = _container(tester).read(recordStoreProvider);
    for (final ch in ['keep', 'yours']) {
      await AppHarness.run(
        tester,
        () => store.put(RecordKind.chapter, 'napoleon.$ch'),
      );
    }
    await AppHarness.settle(tester);
    expect(find.byType(TextField), findsOneWidget);
  });

  testWidgets('chapters of another leader do not open it', (tester) async {
    await _pump(tester, FakeLeaderChatApi(), done: []);
    final store = _container(tester).read(recordStoreProvider);
    for (final ch in _chapters) {
      await AppHarness.run(
        tester,
        () => store.put(RecordKind.chapter, 'ashoka.$ch'),
      );
    }
    await AppHarness.settle(tester);
    expect(find.text('5 chapters left'), findsOneWidget);
  });

  testWidgets('the saved chat comes back and can be cleared', (tester) async {
    final api = FakeLeaderChatApi()
      ..stored = const [
        LeaderMessage(id: '1', fromUser: true, text: 'I failed'),
        LeaderMessage(
          id: '2',
          fromUser: false,
          text: 'I lost my fleet.',
          chapters: ['overcome'],
        ),
      ];
    await _pump(tester, api);
    expect(find.text('I lost my fleet.'), findsOneWidget);
    expect(find.text('Chapter 4'), findsOneWidget);
    await _tap(tester, find.text('Clear this chat'));
    await _tap(tester, find.text('Clear chat'));
    expect(api.clears, 1);
    expect(find.text('I lost my fleet.'), findsNothing);
  });

  group('when the server says no', () {
    for (final (name, error, words) in [
      (
        'daily cap',
        _http(429, 'chat_daily_cap', retry: 3600),
        'It has answered a lot today. Back tomorrow.',
      ),
      (
        'resting',
        _http(503, 'chat_resting', retry: 300),
        'It needs a short break. Try again in a few minutes.',
      ),
      (
        'too fast',
        _http(429, 'rate_limited', retry: 5),
        'Too many questions in a row. Wait a few seconds.',
      ),
      ('signed out', _http(401, 'unauthorized'), 'Please sign in again'),
      (
        'offline',
        const ApiException(code: ApiException.offline),
        'Chat needs internet',
      ),
    ]) {
      testWidgets('$name: says so, keeps the words, stops input', (
        tester,
      ) async {
        await _pump(tester, FakeLeaderChatApi()..sendError = error);
        await _ask(tester, 'My words');
        expect(find.text(words), findsWidgets);
        expect(_field(tester).enabled, isFalse);
        expect(_field(tester).controller!.text, 'My words');
        expect(
          tester.widget<ProblemChips>(find.byType(ProblemChips)).onTap,
          isNull,
        );
      });
    }

    testWidgets('a failure can be sent again', (tester) async {
      final api = FakeLeaderChatApi()..sendError = _http(500, 'internal_error');
      await _pump(tester, api);
      await _ask(tester, 'My words');
      expect(find.text('Something went wrong'), findsOneWidget);
      api.sendError = null;
      await _tap(tester, find.text('Try again'));
      expect(api.sent, ['My words', 'My words']);
      expect(find.text('I put my effort into mathematics.'), findsOneWidget);
      expect(find.text('Something went wrong'), findsNothing);
      expect(_field(tester).controller!.text, '');
    });

    testWidgets('after the wait, too fast can be tried again', (tester) async {
      final api = FakeLeaderChatApi()
        ..sendError = _http(429, 'rate_limited', retry: 5);
      await _pump(tester, api);
      await _ask(tester, 'My words');
      await _tap(tester, find.text('Try again'));
      expect(api.sent, hasLength(1));
      api.sendError = null;
      await tester.pump(const Duration(seconds: 6));
      await _tap(tester, find.text('Try again'));
      expect(api.sent, hasLength(2));
    });

    testWidgets('losing and finding the connection', (tester) async {
      final h = await _pump(tester, FakeLeaderChatApi());
      h.net.add(false);
      await AppHarness.settle(tester);
      expect(find.text('Chat needs internet'), findsWidgets);
      expect(_field(tester).enabled, isFalse);
      h.net.add(true);
      await AppHarness.settle(tester);
      expect(find.text('Chat needs internet'), findsNothing);
      expect(_field(tester).enabled, isTrue);
    });
  });

  testWidgets('a leader that is not ready says coming soon', (tester) async {
    final index =
        jsonDecode(await FakeStorySource().storyJson('leaders')) as Map;
    final waiting = (index['leaders'] as List)
        .where((l) => (l as Map)['ready'] == false)
        .firstOrNull;
    if (waiting == null) return; // every leader is written
    await _pump(tester, FakeLeaderChatApi(), leader: waiting['id'] as String);
    expect(find.text('Coming soon'), findsOneWidget);
  });

  testWidgets('no story: an error with a way to try again', (tester) async {
    final story = _BrokenStory();
    await _pump(tester, FakeLeaderChatApi(), story: story);
    expect(find.byType(ErrorState), findsOneWidget);
    story.broken = false;
    await _tap(tester, find.text('Try again'));
    expect(find.byType(TextField), findsOneWidget);
  });

  testWidgets('large text on a small phone does not overflow', (tester) async {
    final api = FakeLeaderChatApi();
    await _pump(tester, api);
    tester.view.physicalSize = const Size(320, 600) * 2.625;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await AppHarness.settle(tester);
    await _ask(tester, 'A question');
    expect(tester.takeException(), isNull);
  });

  testWidgets('another account does not see the chat', (tester) async {
    final api = FakeLeaderChatApi();
    await _pump(tester, api);
    await _ask(tester, 'A private worry');
    final c = _container(tester);
    expect(
      c.read(leaderChatControllerProvider('napoleon')).messages,
      hasLength(2),
    );
    await AppHarness.run(
      tester,
      () => c.read(authControllerProvider.notifier).signOut(),
    );
    await AppHarness.settle(tester);
    expect(c.read(leaderChatControllerProvider('napoleon')).messages, isEmpty);
  });

  test('only a known kind is a reply', () {
    expect(
      () => LeaderMessage.fromReply({'kind': 'other', 'text': 'x'}),
      throwsA(isA<ApiException>()),
    );
    final m = LeaderMessage.fromReply({
      'kind': 'help',
      'text': 'x',
      'chapter_refs': <String>[],
      'message_id': 'a',
    });
    expect((m.help, m.outOfScope, m.id), (true, false, 'a'));
  });

  testWidgets('the real client: paths, body and stored chapters', (
    tester,
  ) async {
    final server = _Server();
    await _pump(tester, null, backend: server);
    expect(find.text('Old answer'), findsOneWidget);
    expect(find.text('Chapter 3'), findsOneWidget);
    expect(find.byType(HelpCard), findsOneWidget);
    await _ask(tester, 'My words');
    expect(server.body, {'message': 'My words'});
    expect(find.text('Server reply'), findsOneWidget);
    expect(find.text('Chapter 5'), findsOneWidget);
    await _tap(tester, find.text('Clear this chat'));
    await _tap(tester, find.text('Clear chat'));
    expect(server.chatCalls, [
      'GET /v1/me/chat/leader-napoleon',
      'POST /v1/leaders/napoleon/chat',
      'DELETE /v1/me/chat/leader-napoleon',
    ]);
  });
}

class _Server extends FakeAuthBackend {
  final chatCalls = <String>[];
  Object? body;

  @override
  Future<ResponseBody> fetch(
    RequestOptions o,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final path = o.uri.path;
    if (!path.contains('/leaders/') && !path.startsWith('/v1/me/chat/')) {
      return super.fetch(o, requestStream, cancelFuture);
    }
    chatCalls.add('${o.method} $path');
    if (o.method == 'POST') {
      body = jsonDecode(
        utf8.decode(await requestStream!.expand((b) => b).toList()),
      );
    }
    final json = switch (o.method) {
      'GET' => {
        'messages': [
          {
            'id': '1',
            'role': 'user',
            'text': 'Old',
            'kind': null,
            'lesson_refs': <Object>[],
          },
          {
            'id': '2',
            'role': 'assistant',
            'text': 'Old answer',
            'kind': 'answer',
            'lesson_refs': [
              {'chapter': 'keep'},
            ],
          },
          {
            'id': '3',
            'role': 'assistant',
            'text': 'Reach out.',
            'kind': 'help',
            'lesson_refs': <Object>[],
          },
        ],
        'has_more': false,
      },
      'POST' => {
        'kind': 'answer',
        'text': 'Server reply',
        'chapter_refs': ['yours'],
        'remaining_today': 19,
        'message_id': '4',
      },
      _ => null,
    };
    return ResponseBody.fromString(
      json == null ? '' : jsonEncode(json),
      json == null ? 204 : 200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }
}
