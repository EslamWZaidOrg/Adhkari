import 'package:adhkari/app/router.dart';
import 'package:adhkari/core/prayer_times.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/prayer/month_screen.dart';
import 'package:adhkari/features/qibla/qibla_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app.dart';

Future<void> _open(WidgetTester tester, TestApp app, String route) async {
  await app.pump(tester);
  ProviderScope.containerOf(tester.element(find.byType(NavigationBar)))
      .read(routerProvider)
      .push(route)
      .ignore();
  await tester.pumpAndSettle();
}

TestApp _app({PrayerSettings? prayer, bool senior = false}) => TestApp(
  now: DateTime(2026, 3, 19, 8),
  settings: AppSettings(
    onboarded: true,
    seniorMode: senior,
    prayer: prayer ?? cairo,
  ),
);

/// What a screen reader hears for the day whose label has [date] in it.
Finder _day(String date) => find.bySemanticsLabel(RegExp(date));

void main() {
  testWidgets('the prayer times screen leads to the qibla and the month', (
    tester,
  ) async {
    await _open(tester, _app(), AppRoutes.prayerTimes);
    for (final (row, screen) in [
      ('القبلة', QiblaScreen),
      ('مواقيت الشهر', PrayerMonthScreen),
    ]) {
      await tester.scrollUntilVisible(
        find.text(row),
        200,
        scrollable: find.byType(Scrollable).hitTestable().first,
      );
      // Built is not yet on the screen.
      await tester.ensureVisible(find.text(row));
      await tester.pumpAndSettle();
      await tester.tap(find.text(row));
      await tester.pumpAndSettle();
      expect(find.byType(screen), findsOneWidget);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
    }
  });

  testWidgets('it opens on today and moves between months', (tester) async {
    final semantics = tester.ensureSemantics();
    tester.view.physicalSize = const Size(400, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await _open(tester, _app(), AppRoutes.prayerMonth);

    expect(find.text('مارس ٢٠٢٦'), findsOneWidget);
    expect(find.text('رمضان – شوال ١٤٤٧ هـ'), findsOneWidget);
    final today = _day('^النهارده، .*١٩ مارس');
    expect(today, findsOneWidget);
    expect(find.text('النهارده'), findsOneWidget);
    expect(tester.getRect(find.text('النهارده')).top, inExclusiveRange(0, 700));

    await tester.tap(find.byTooltip('الشهر الجاي'));
    await tester.pumpAndSettle();
    expect(find.text('أبريل ٢٠٢٦'), findsOneWidget);
    expect(find.text('النهارده'), findsNothing);
    await tester.tap(find.byTooltip('الشهر اللي فات'));
    await tester.tap(find.byTooltip('الشهر اللي فات'));
    await tester.pumpAndSettle();
    expect(find.text('فبراير ٢٠٢٦'), findsOneWidget);
    expect(_day('٢٨ فبراير'), findsOneWidget);
    expect(_day('٢٩ فبراير'), findsNothing);
    semantics.dispose();
  });

  testWidgets('each day has the times of the prayer times screen', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final adjusted = cairo.copyWith(adjustments: {PrayerTime.fajr: 7});
    await _open(tester, _app(prayer: adjusted), AppRoutes.prayerMonth);
    final at = adjusted.timesOn(DateTime(2026, 3, 1))[PrayerTime.fajr]!;
    final plain = cairo.timesOn(DateTime(2026, 3, 1))[PrayerTime.fajr]!;
    expect(at.difference(plain), const Duration(minutes: 7));
    String clock(DateTime time) => const AppSettings().number(time.minute);
    final label = tester.getSemantics(_day(' ١ مارس')).label;
    expect(label, contains('الفجر'));
    expect(label, contains(clock(at).padLeft(2, '٠')));
    semantics.dispose();
  });

  testWidgets('a table where it fits, cards for large text and seniors', (
    tester,
  ) async {
    useSmallScreen(tester);
    await _open(tester, _app(), AppRoutes.prayerMonth);
    expect(find.text('اليوم'), findsOneWidget);
    expect(find.text('الفجر'), findsOneWidget);
    expect(tester.takeException(), isNull);

    for (final (scale, senior) in [(2.0, false), (1.0, true)]) {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      await _open(tester, _app(senior: senior), AppRoutes.prayerMonth);
      expect(find.text('اليوم'), findsNothing);
      // One in each of the 31 cards.
      expect(find.text('الفجر'), findsNWidgets(31));
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('without a city it asks to choose one', (tester) async {
    await _open(tester, TestApp(), AppRoutes.prayerMonth);
    expect(find.text('اختار المدينة'), findsOneWidget);
  });
}
