import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:maximus/app/router.dart';
import 'package:maximus/core/gallery/gallery_screen.dart';
import 'package:maximus/core/theme/theme_controller.dart';
import 'package:maximus/core/theme/tokens.dart';

import 'app_harness.dart';
import 'helpers.dart';

void main() {
  textScaleTests();
  testWidgets('tabs switch screens and Settings switches the theme', (
    tester,
  ) async {
    usePixel8(tester);
    await AppHarness.pump(tester);
    expect(find.text('Home'), findsWidgets);

    await tester.tap(find.text('Library'));
    await AppHarness.settle(tester);
    expect(find.text('FEATURED'), findsOneWidget);

    // The study list is the first Library section; there is no Study tab.
    expect(find.text('Your study list'), findsOneWidget);
    expect(find.text('Study'), findsNothing);

    await tester.tap(find.text('Home'));
    await AppHarness.settle(tester);
    await tester.tap(find.bySemanticsLabel('Profile'));
    await AppHarness.settle(tester);
    await tester.tap(find.bySemanticsLabel('Settings'));
    await AppHarness.settle(tester);
    expect(find.text('THEME'), findsOneWidget);

    await tester.tap(find.text('Sepia'));
    await AppHarness.settle(tester);
    final ctx = tester.element(find.text('THEME'));
    expect(Theme.of(ctx).extension<MxColors>(), MxColors.sepia);
    final container = ProviderScope.containerOf(ctx);
    expect(container.read(themeSettingsProvider).variant, MxThemeVariant.sepia);
  });

  testWidgets('system text scale is capped at 1.15, screens still fit', (
    tester,
  ) async {
    usePixel8(tester);
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await AppHarness.pump(tester);
    final ctx = tester.element(find.text('Library'));
    expect(MediaQuery.textScalerOf(ctx).scale(100), closeTo(115, 1e-9));
    for (final tab in ['Library', 'Home']) {
      await tester.tap(find.text(tab));
      await AppHarness.settle(tester);
      expect(tester.takeException(), isNull, reason: tab);
    }
    await tester.tap(find.bySemanticsLabel('Profile'));
    await AppHarness.settle(tester);
    await tester.tap(find.bySemanticsLabel('Settings'));
    await AppHarness.settle(tester);
    expect(tester.takeException(), isNull, reason: 'Settings');
  });

  testWidgets('a /study deep link lands on Library', (tester) async {
    usePixel8(tester);
    await AppHarness.pump(
      tester,
      overrides: [
        routerProvider.overrideWith((ref) {
          final r = buildRouter(initialLocation: '/study');
          ref.onDispose(r.dispose);
          return r;
        }),
      ],
    );
    expect(find.text('FEATURED'), findsOneWidget);
    expect(find.text('Your study list'), findsOneWidget);
  });

  for (final variant in MxThemeVariant.values) {
    testWidgets('gallery renders every section in ${variant.name}', (
      tester,
    ) async {
      usePixel8(tester);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            themeSettingsProvider.overrideWith(
              () => _Fixed(ThemeSettings(variant: variant)),
            ),
          ],
          child: const MaterialApp(home: GalleryScreen()),
        ),
      );
      await tester.pumpAndSettle();
      final list = find.byType(Scrollable).first;
      // Scroll to the last section; any overflow or build error fails here.
      // Fixed pumps, not pumpAndSettle: skeletons and the spinner loop.
      await tester.scrollUntilVisible(
        find.text('Maximus'),
        600,
        scrollable: list,
      );
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Maximus'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('gallery opens the title sheet modal', (tester) async {
    usePixel8(tester);
    await tester.pumpWidget(
      const ProviderScope(child: MaterialApp(home: GalleryScreen())),
    );
    await tester.pumpAndSettle();
    final open = find.text('Open title sheet');
    await tester.scrollUntilVisible(
      open,
      600,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(open);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(open);
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('8 lessons · 48 min'), findsOneWidget);
    expect(find.text('Add to study list'), findsWidgets);
  });
}

class _Fixed extends ThemeSettingsController {
  _Fixed(this.initial);
  final ThemeSettings initial;

  @override
  ThemeSettings build() => initial;
}

void textScaleTests() {
  for (final (scale, expected) in [
    (1.0, 1.0),
    (1.5, 1.15),
    (2.0, 1.15),
    (3.0, 1.15),
  ]) {
    testWidgets('OS text scale $scale reaches the app as $expected', (
      tester,
    ) async {
      usePixel8(tester);
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await AppHarness.pump(tester);
      final ctx = tester.element(find.text('Home').first);
      expect(
        MediaQuery.textScalerOf(ctx).scale(10),
        closeTo(10 * expected, 0.01),
      );
    });
  }
}
