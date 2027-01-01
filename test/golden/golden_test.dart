@Tags(['golden'])
library;

import 'package:adhkari/app/router.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/settings.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app.dart';

// Update with: flutter test --update-goldens test/golden
void main() {
  setUpAll(loadAppFonts);

  const variants = {
    'light': (ThemeMode.light, 1.0),
    'dark': (ThemeMode.dark, 1.0),
    'light_200': (ThemeMode.light, 2.0),
  };
  // The prayer times are drawn in the time zone of the machine: UTC in CI.
  testWidgets('English and prayer times', (tester) async {
    tester.view.physicalSize = const Size(412, 892);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final app = TestApp(
      settings: AppSettings(
        onboarded: true,
        themeMode: ThemeMode.light,
        prayer: cairo,
      ),
    );
    await app.pump(tester);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(NavigationBar)),
    );
    Future<void> show(String route, String name) async {
      container.read(routerProvider).go(route);
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/$name.png'),
      );
    }

    await show(AppRoutes.prayerTimes, 'prayer_times_ar');
    await container
        .read(settingsProvider.notifier)
        .change(
          (s) => s
              .inLanguage(AppLanguage.english)
              .copyWith(showTransliteration: true),
        );
    await show(AppRoutes.home, 'home_en');
    await show(AppRoutes.prayerTimes, 'prayer_times_en');
    await show(AppRoutes.session(WirdKind.morning), 'session_en');
    await show(AppRoutes.settings, 'settings_en');
  });

  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    testWidgets('the main screens of version 2, ${mode.name}', (tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await TestApp(
        settings: AppSettings(onboarded: true, themeMode: mode, prayer: cairo),
      ).pump(tester);
      final router = ProviderScope.containerOf(
        tester.element(find.byType(NavigationBar)),
      ).read(routerProvider);
      for (final (route, name) in [
        (AppRoutes.tasbih, 'tasbih'),
        (AppRoutes.quran, 'quran'),
        (AppRoutes.listenReciters, 'reciters'),
        (AppRoutes.adhan, 'adhan'),
        (AppRoutes.reminders, 'reminders'),
        (AppRoutes.khatmaFamily, 'khatma_family'),
      ]) {
        router.go(route);
        await tester.pumpAndSettle();
        // Files and pictures are read in real time.
        await tester.runAsync(() async {
          await Future<void>.delayed(const Duration(milliseconds: 300));
          await tester.pump();
          for (final image in find.byType(Image).evaluate()) {
            await precacheImage((image.widget as Image).image, image);
          }
        });
        await tester.pumpAndSettle();
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('goldens/${name}_${mode.name}.png'),
        );
      }
    });
  }

  for (final MapEntry(key: name, value: (mode, scale)) in variants.entries) {
    testWidgets('home, session and documentation, $name', (tester) async {
      tester.view.physicalSize = const Size(412, 892);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await TestApp(settings: AppSettings(onboarded: true, themeMode: mode))
          .pump(tester);
      Future<void> matches(String screen) => expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/${screen}_$name.png'),
      );
      await matches('home');

      ProviderScope.containerOf(tester.element(find.byType(NavigationBar)))
          .read(routerProvider)
          .push(AppRoutes.session(WirdKind.morning))
          .ignore();
      await tester.pumpAndSettle();
      await matches('session');
      await tester.tap(find.byTooltip('التوثيق'));
      await tester.pumpAndSettle();
      await matches('documentation');
    });
  }
}
