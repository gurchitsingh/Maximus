// The source sheet (picture 16) and "Share this idea" (picture 21).
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:maximus/features/ideas/idea_card.dart';
import 'package:maximus/features/share/picture_out.dart';
import 'package:maximus/features/share/source_sheet.dart';

import '../../app_harness.dart';
import '../../fakes/v2_content.dart';
import '../../helpers.dart';
import '../reader_pages_flow_test.dart' show openJourney, swipeToNextPage;
import '../s6_flow_test.dart' show tapAndSettle;

class FakeGallery implements GallerySaver {
  FakeGallery(this.can);
  final bool can;
  Uint8List? saved;

  @override
  Future<bool> supported() async => can;

  @override
  Future<bool> save(Uint8List png) async {
    saved = png;
    return true;
  }
}

Future<void> _sources(WidgetTester tester, List<SourceLink> list) async {
  await tester.pumpWidget(
    themed(
      Builder(
        builder: (context) => TextButton(
          onPressed: () => showSourceSheet(context, list),
          child: const Text('open'),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

/// The end of lesson 1, card turned over.
Future<void> _toIdea(
  WidgetTester tester, {
  required PictureSharer sharer,
  required GallerySaver gallery,
}) async {
  usePixel8(tester);
  await AppHarness.pump(
    tester,
    contentSource: V2DevSource(),
    overrides: [
      pictureSharerProvider.overrideWithValue(sharer),
      gallerySaverProvider.overrideWithValue(gallery),
    ],
  );
  await openJourney(tester);
  await tapAndSettle(tester, find.text('Continue'));
  await swipeToNextPage(tester);
  await tapAndSettle(tester, find.bySemanticsLabel('Next lesson'));
  expect(find.byType(IdeaCard), findsOneWidget);
  expect(find.bySemanticsLabel('Share this idea'), findsNothing);
  await tapAndSettle(tester, find.text('Turn it over'));
  await tapAndSettle(tester, find.bySemanticsLabel('Share this idea'));
}

/// Drawing the PNG needs real time, outside the test's fake clock.
Future<void> _until(WidgetTester tester, bool Function() done) async {
  for (var i = 0; i < 100 && !done(); i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump(const Duration(milliseconds: 20));
  }
  expect(done(), isTrue);
}

(int, int) _size(Uint8List png) {
  final d = ByteData.sublistView(png);
  return (d.getUint32(16), d.getUint32(20));
}

void main() {
  const wiki = (
    name: 'Napoleon',
    url: 'https://en.wikipedia.org/wiki/Napoleon',
  );

  testWidgets('sources are listed and open', (tester) async {
    final opened = <Uri>[];
    final real = openSourceLink;
    addTearDown(() => openSourceLink = real);
    openSourceLink = (url) async {
      opened.add(url);
      return true;
    };
    await _sources(tester, [wiki]);
    expect(find.text('Where this comes from'), findsOneWidget);
    expect(find.textContaining('from Wikipedia'), findsOneWidget);
    expect(find.text('Wikipedia, CC BY-SA 4.0'), findsOneWidget);
    await tester.tap(find.text('Napoleon'));
    await tester.pumpAndSettle();
    expect(opened, [Uri.parse(wiki.url)]);
  });

  testWidgets('a page that will not open is said', (tester) async {
    final real = openSourceLink;
    addTearDown(() => openSourceLink = real);
    openSourceLink = (_) async => false;
    await _sources(tester, [wiki]);
    await tester.tap(find.text('Napoleon'));
    await tester.pumpAndSettle();
    expect(find.text('That page would not open.'), findsOneWidget);
  });

  testWidgets('no sources says so and claims nothing', (tester) async {
    await _sources(tester, const []);
    expect(find.text('No sources are listed for this yet.'), findsOneWidget);
    expect(find.textContaining('Wikipedia'), findsNothing);
  });

  testWidgets('another site is not called Wikipedia', (tester) async {
    await _sources(tester, const [
      (name: 'A museum page', url: 'https://example.org/a'),
    ]);
    expect(find.textContaining('Wikipedia'), findsNothing);
    expect(find.text('example.org'), findsOneWidget);
  });

  testWidgets('the idea is shared as a 1080 by 1440 picture', (tester) async {
    Uint8List? shared;
    await _toIdea(
      tester,
      sharer: (png) async => shared = png,
      gallery: FakeGallery(false),
    );
    expect(find.text('Save to gallery'), findsNothing);
    await tester.tap(find.text('Share picture'));
    await _until(tester, () => shared != null);
    expect(_size(shared!), (1080, 1440));
  });

  testWidgets('Save to gallery where the phone allows it', (tester) async {
    final gallery = FakeGallery(true);
    await _toIdea(tester, sharer: (_) async {}, gallery: gallery);
    await tester.tap(find.text('Save to gallery'));
    await _until(tester, () => gallery.saved != null);
    await tester.pump();
    expect(find.text('Saved to your gallery.'), findsOneWidget);
  });
}
