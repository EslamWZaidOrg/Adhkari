import 'package:adhkari/app/router.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/settings.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../test/support/app.dart';

// Renders the store screenshots. Not part of the test suite. Run it with:
//   flutter test --update-goldens store/screenshots_test.dart
void main() {
  setUpAll(loadAppFonts);

  Future<void> shoot(
    WidgetTester tester,
    String name,
    String route, {
    int hour = 8,
    ThemeMode mode = ThemeMode.light,
    Future<void> Function()? before,
  }) async {
    tester.view.physicalSize = const Size(1080, 1920);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    final app = TestApp(
      now: DateTime(2026, 3, 19, hour),
      settings: AppSettings(onboarded: true, themeMode: mode),
    );
    for (final day in [1, 2, 3, 5, 6, 7, 8, 10, 11, 12, 14, 15, 17, 18]) {
      await app.db.saveStep(
        day: '2026-03-${'$day'.padLeft(2, '0')}',
        kind: WirdKind.morning,
        dhikrId: 'x',
        count: 1,
        skipped: false,
        currentId: 'x',
      );
    }
    await app.pump(tester);
    ProviderScope.containerOf(tester.element(find.byType(NavigationBar)))
        .read(routerProvider)
        .go(route);
    await tester.pumpAndSettle();
    await before?.call();
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('screenshots/$name.png'),
    );
  }

  testWidgets('home', (t) => shoot(t, '1_home', AppRoutes.home));
  testWidgets('session', (t) {
    return shoot(
      t,
      '2_session',
      AppRoutes.session(WirdKind.morning),
      before: () async {
        for (var i = 0; i < 6; i++) {
          await t.tap(find.text('تخطٍّ'));
          await t.pumpAndSettle();
        }
      },
    );
  });
  testWidgets('documentation', (t) {
    return shoot(
      t,
      '3_documentation',
      AppRoutes.session(WirdKind.morning),
      before: () => t.tap(find.byTooltip('التوثيق')),
    );
  });
  testWidgets('night', (t) {
    return shoot(
      t,
      '4_dark',
      AppRoutes.session(WirdKind.evening),
      hour: 20,
      mode: ThemeMode.dark,
      before: () async {
        for (var i = 0; i < 3; i++) {
          await t.tap(find.text('تخطٍّ'));
          await t.pumpAndSettle();
        }
      },
    );
  });
  testWidgets('memorize', (t) {
    return shoot(
      t,
      '5_memorize',
      AppRoutes.memorizeDhikr(devContent.of(WirdKind.morning)[6].id),
      hour: 12,
      before: () => t.tap(find.text('ربع')),
    );
  });
  testWidgets('calendar', (t) => shoot(t, '6_calendar', AppRoutes.progress));
}
