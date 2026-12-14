// Splash (Welcome): the disc is about 30 percent smaller than the old 168.
import 'package:flutter_test/flutter_test.dart';
import 'package:maximus/core/widgets/widgets.dart';

import '../../app_harness.dart';
import '../../helpers.dart';

void main() {
  testWidgets('splash logo is 30 percent smaller (118, was 168)', (
    tester,
  ) async {
    usePixel8(tester);
    await AppHarness.pump(tester, signedIn: false);
    expect(find.bySemanticsLabel('Continue'), findsOneWidget);
    final logo = tester.widget<MxLogo>(find.byType(MxLogo));
    expect(logo.size, 118);
    expect(logo.size / 168, closeTo(0.7, 0.01));
  });
}
