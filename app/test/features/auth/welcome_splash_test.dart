// Welcome: the painting, the name and the two ways in.
import 'package:flutter_test/flutter_test.dart';
import 'package:maximus/core/widgets/widgets.dart';

import '../../app_harness.dart';
import '../../helpers.dart';

void main() {
  testWidgets('names the app and offers both ways in', (
    tester,
  ) async {
    usePixel8(tester);
    await AppHarness.pump(tester, signedIn: false);
    expect(find.text('Get started'), findsOneWidget);
    expect(find.text('I already have an account'), findsOneWidget);
    expect(find.text('Maximus'), findsOneWidget);
    expect(find.byType(PosterImage), findsOneWidget);
    // Marky comes in with the first question, not here.
    expect(find.byType(Marky), findsNothing);
  });
}
