// Start from my problem, two leaders, and the playbook (pictures 9, 10, 12, 13).
import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart' show BooleanExpressionOperators;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:maximus/app/router.dart';
import 'package:maximus/data/records/record_store.dart';
import 'package:maximus/data/repositories/story_repository.dart';
import 'package:maximus/features/leaders/leader_screen.dart';
import 'package:maximus/features/playbook/note_field.dart';

import '../../app_harness.dart';
import '../../fakes/fake_story_source.dart';
import '../../helpers.dart';

/// The take of napoleon's try card and of two other cards.
const tryText = 'Before you speak, stop, look up and take one breath.';
const revealText = 'Let people underestimate you. Then be ready.';

Future<AppHarness> open(
  WidgetTester tester,
  String location, {
  StorySource? source,
  Map<String, Map<String, dynamic>> habits = const {},
}) async {
  usePixel8(tester);
  final h = await AppHarness.pump(
    tester,
    overrides: [
      storySourceProvider.overrideWithValue(source ?? FakeStorySource()),
    ],
  );
  final store = SettingsRecordStore(h.db);
  for (final MapEntry(:key, :value) in habits.entries) {
    await AppHarness.run(tester, () => store.put(RecordKind.habit, key, value));
  }
  unawaited(
    GoRouter.of(tester.element(find.byType(Navigator).last)).push(location),
  );
  await AppHarness.settle(tester);
  return h;
}

/// The saved records of [kind], key to data.
Future<Map<String, dynamic>> records(
  WidgetTester tester,
  AppHarness h,
  RecordKind kind,
) async {
  final rows = await AppHarness.run(
    tester,
    () => (h.db.select(
      h.db.records,
    )..where((t) => t.kind.equals(kind.value) & t.deleted.not())).get(),
  );
  return {for (final r in rows) r.key: jsonDecode(r.data)};
}

Future<void> tap(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.text(text));
  await tester.tap(find.text(text));
  await AppHarness.settle(tester);
}

class BrokenSource implements StorySource {
  bool broken = true;

  @override
  Future<String> storyJson(String path) => broken
      ? Future.error(StateError('offline'))
      : FakeStorySource().storyJson(path);
}

void main() {
  testWidgets('a problem leads to its leaders, then to the leader', (t) async {
    await open(t, AppRoute.leaderProblems.path);
    expect(find.text('What is on your mind?'), findsOneWidget);

    await tap(t, 'Someone disrespected me');
    expect(find.text('They faced it too.'), findsOneWidget);
    expect(
      find.text('Bullied at school for his accent and his size.'),
      findsOneWidget,
    );

    await tap(t, 'Napoleon');
    expect(
      t.widget<LeaderScreen>(find.byType(LeaderScreen)).leaderId,
      'napoleon',
    );
  });

  testWidgets('a failed load offers to try again', (t) async {
    final source = BrokenSource();
    await open(t, AppRoute.leaderProblems.path, source: source);
    source.broken = false;
    await tap(t, 'Try again');
    expect(find.text('I failed'), findsOneWidget);
  });

  testWidgets('an unknown problem says so', (t) async {
    await open(t, AppRoute.leaderMatch.location({'problemId': 'nope'}));
    expect(find.text('Nothing here yet'), findsOneWidget);
  });

  testWidgets('the choice between two leaders is saved and can change', (
    t,
  ) async {
    final h = await open(
      t,
      AppRoute.leaderPair.location({'pairId': 'after-you-win'}),
    );
    expect(find.text('What do you do after you win?'), findsOneWidget);
    expect(find.text('Austerlitz, 1805'), findsOneWidget);
    expect(find.text('Whose way would you take?'), findsOneWidget);
    expect(find.text('Next pair'), findsOneWidget);
    expect(find.textContaining('%'), findsNothing);

    // The name is on the portrait and on the button.
    Future<void> choose(String name) async {
      await t.tap(find.text(name).last);
      await AppHarness.settle(t);
    }

    await choose('Ashoka');
    await choose('Napoleon');
    expect(find.text('Saved in your playbook'), findsOneWidget);
    final saved = await records(t, h, RecordKind.pairChoice);
    expect(saved, {
      'after-you-win': {'leader_id': 'napoleon'},
    });
  });

  testWidgets('choices show in the playbook and open their pair', (t) async {
    final h = await open(
      t,
      AppRoute.leaderPair.location({'pairId': 'after-you-win'}),
    );
    await t.tap(find.text('Napoleon').last);
    await AppHarness.settle(t);
    unawaited(
      GoRouter.of(t.element(find.byType(Navigator).last))
          .push(AppRoute.playbook.path),
    );
    await AppHarness.settle(t);

    // Choices alone are not an empty playbook.
    expect(find.text('No habits yet'), findsNothing);
    expect(find.text('Your choices'), findsOneWidget);
    expect(find.text('Napoleon'), findsOneWidget);
    expect(find.text('Your habits'), findsNothing);

    await tap(t, 'What do you do after you win?');
    expect(find.text('Saved in your playbook'), findsOneWidget);
    expect((await records(t, h, RecordKind.pairChoice)).length, 1);
  });

  testWidgets('no choices, no section', (t) async {
    await open(
      t,
      AppRoute.playbook.path,
      habits: {
        'napoleon.yours-1': {'status': 'new', 'note': ''},
      },
    );
    expect(find.text('Your choices'), findsNothing);
  });

  testWidgets('an empty playbook leads to the leaders', (t) async {
    await open(t, AppRoute.playbook.path);
    expect(find.text('No habits yet'), findsOneWidget);
    await tap(t, 'Meet the leaders');
    expect(find.text('Learn from a leader'), findsOneWidget);
  });

  testWidgets('today asks how it went and keeps a private note', (t) async {
    final h = await open(
      t,
      AppRoute.playbook.path,
      habits: {
        'napoleon.yours-1': {'status': 'new', 'note': ''},
      },
    );
    expect(find.text('Today, from Napoleon'), findsOneWidget);
    expect(find.text(tryText), findsOneWidget);
    expect(find.text('Your habits'), findsNothing);

    await tap(t, 'Not yet');
    expect(find.text('Only you can see this.'), findsOneWidget);
    await t.enterText(find.byType(TextField), 'x' * 600);
    await AppHarness.settle(t);

    final data = (await records(t, h, RecordKind.habit))['napoleon.yours-1'];
    expect(data['status'], 'not_yet');
    expect(data['note'], 'x' * NoteField.maxLength);
  });

  testWidgets('other habits show their status, edit and remove', (t) async {
    final h = await open(
      t,
      AppRoute.playbook.path,
      habits: {
        'napoleon.keep-2': {'status': 'worked', 'note': 'It did'},
        'napoleon.yours-1': {'status': 'new', 'note': ''},
        // A card that no longer exists shows nothing.
        'napoleon.gone-1': {'status': 'new', 'note': ''},
      },
    );
    expect(find.text(tryText), findsOneWidget);
    expect(find.text('Your habits'), findsOneWidget);
    expect(find.text('Napoleon, worked'), findsOneWidget);

    await tap(t, revealText);
    expect(find.text('It did'), findsOneWidget);
    // Today's card has its own "Not yet"; the sheet's is on top.
    await t.tap(find.text('Not yet').last);
    await AppHarness.settle(t);
    await t.enterText(find.byType(TextField), 'Later');
    await AppHarness.settle(t);
    var saved = await records(t, h, RecordKind.habit);
    expect(saved['napoleon.keep-2'], {'status': 'not_yet', 'note': 'Later'});

    await tap(t, 'Remove habit');
    saved = await records(t, h, RecordKind.habit);
    expect(saved.keys, isNot(contains('napoleon.keep-2')));
    expect(find.text(revealText), findsNothing);
  });
}
