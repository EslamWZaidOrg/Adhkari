import 'package:adhkari/app/router.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/settings.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../test/support/app.dart';

// Renders the store screenshots. Not part of the test suite. Run it with:
//   TZ=Africa/Cairo flutter test --update-goldens store/screenshots_test.dart
// The prayer times are drawn in the time zone of the machine.
void main() {
  setUpAll(loadAppFonts);

  /// Taps [finder] if the screen has it, so that a change of layout costs a
  /// detail of a picture and not the whole run.
  Future<void> tapIfThere(
    WidgetTester tester,
    Finder finder, {
    int times = 1,
  }) async {
    for (var i = 0; i < times && finder.evaluate().isNotEmpty; i++) {
      await tester.tap(finder.first, warnIfMissed: false);
      await tester.pumpAndSettle();
    }
  }

  Future<void> shoot(
    WidgetTester tester,
    String name,
    String route, {
    int hour = 8,
    ThemeMode mode = ThemeMode.dark,
    Future<void> Function()? before,
  }) async {
    // Tests draw shadows as black blocks; the pictures need the real ones.
    debugDisableShadows = false;
    tester.view.physicalSize = const Size(1080, 1920);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    final app = TestApp(
      now: DateTime(2026, 3, 19, hour),
      settings: AppSettings(onboarded: true, themeMode: mode, prayer: cairo),
    );
    for (final day in [1, 2, 3, 5, 6, 7, 8, 10, 11, 12, 14, 15, 17, 18]) {
      final key = '2026-03-${'$day'.padLeft(2, '0')}';
      for (final kind in [WirdKind.morning, if (day.isEven) WirdKind.evening]) {
        await app.db.saveStep(
          day: key,
          kind: kind,
          dhikrId: 'x',
          count: 1,
          skipped: false,
          currentId: 'x',
        );
        await app.db.markCompleted(key, kind, app.now);
      }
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
    debugDisableShadows = true;
  }

  testWidgets('home', (t) => shoot(t, '1_home', AppRoutes.home));
  testWidgets('session', (t) {
    return shoot(
      t,
      '2_session',
      AppRoutes.session(WirdKind.morning),
      before: () => tapIfThere(t, find.text('تخطٍّ'), times: 6),
    );
  });
  testWidgets('library', (t) => shoot(t, '3_library', AppRoutes.library));
  testWidgets('prayer times', (t) {
    return shoot(t, '4_prayer_times', AppRoutes.prayerTimes, hour: 13);
  });
  testWidgets('tasbih', (t) {
    return shoot(
      t,
      '5_tasbih',
      AppRoutes.tasbih,
      before: () =>
          tapIfThere(t, find.byKey(const ValueKey('tasbih-counter')), times: 7),
    );
  });
  testWidgets('memorize', (t) {
    return shoot(
      t,
      '6_memorize',
      AppRoutes.memorizeDhikr(devContent.of(WirdKind.morning)[6].id),
      hour: 12,
      before: () => tapIfThere(t, find.text('ربع')),
    );
  });
  testWidgets('calendar', (t) => shoot(t, '7_calendar', AppRoutes.progress));
  testWidgets('light', (t) {
    return shoot(t, '8_light', AppRoutes.home, mode: ThemeMode.light);
  });
}
