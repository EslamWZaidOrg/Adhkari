import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/prayer_times.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/dhikr/dhikr_screen.dart';
import 'package:adhkari/features/dhikr/dhikr_text.dart';
import 'package:adhkari/features/home/dhikr_of_day.dart';
import 'package:adhkari/features/home/today_card.dart';
import 'package:adhkari/features/prayer/city_screen.dart';
import 'package:adhkari/features/prayer/countdown.dart';
import 'package:adhkari/features/prayer/prayer_times_screen.dart';
import 'package:adhkari/features/progress/progress_screen.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app.dart';

/// The labels in Arabic, to compare with what is on the screen.
final _l10n = lookupAppLocalizations(const Locale('ar'));

final _withCity = AppSettings(onboarded: true, prayer: cairo);

void _tall(WidgetTester tester) {
  tester.view.physicalSize = const Size(412, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

/// The times are asked for in the middle of the day, so that the test does not
/// depend on the time zone of the machine.
DateTime _after(PrayerTime prayer) => cairo
    .timesOn(DateTime(2026, 3, 10, 12))[prayer]!
    .add(const Duration(minutes: 1));

void main() {
  setUpAll(loadAppFonts);

  group('countdown', () {
    final now = DateTime(2026, 3, 10, 8);

    test('rounds up and never goes below zero', () {
      expect(minutesUntil(now, now.add(const Duration(seconds: 1))), 1);
      expect(minutesUntil(now, now.add(const Duration(minutes: 5))), 5);
      expect(minutesUntil(now, now), 0);
      expect(minutesUntil(now, now.subtract(const Duration(minutes: 1))), 0);
    });

    test('is written in hours and minutes', () {
      const settings = AppSettings();
      String label(int minutes) => countdownLabel(
        _l10n,
        settings,
        now,
        now.add(Duration(minutes: minutes)),
      );
      expect(label(45), _l10n.inTime(_l10n.minutesOnly('٤٥')));
      expect(label(125), _l10n.inTime(_l10n.hoursMinutes('٢', '٥')));
    });

    test('after Isha the day shown is tomorrow', () {
      final upcoming = upcomingPrayer(cairo, _after(PrayerTime.isha));
      expect(upcoming.next, PrayerTime.fajr);
      expect(upcoming.day, cairo.timesOn(DateTime(2026, 3, 11)));
      expect(upcoming.day[PrayerTime.fajr], upcoming.at);
    });
  });

  group('dhikr of the day', () {
    test('is short, general, the same all day and changes the next day', () {
      final today = dhikrOfDay(devContent, '2026-03-10')!;
      expect(dhikrOfDay(devContent, '2026-03-10'), same(today));
      expect(today.isQuran, isFalse);
      expect(
        today.chapters.intersection({Chapter.duas, Chapter.dhikr}),
        isNotEmpty,
      );
      expect(dhikrOfDay(devContent, '2026-03-11')!.id, isNot(today.id));
    });

    test('is left out when nothing fits', () {
      final content = ContentLibrary(
        version: 't',
        adhkar: devContent.of(WirdKind.morning),
      );
      expect(
        dhikrOfDay(
          ContentLibrary(version: 't', adhkar: const []),
          '2026-03-10',
        ),
        isNull,
      );
      expect(
        content.adhkar.where(
          (d) =>
              d.chapters.contains(Chapter.duas) ||
              d.chapters.contains(Chapter.dhikr),
        ),
        isEmpty,
      );
      expect(dhikrOfDay(content, '2026-03-10'), isNull);
    });
  });

  testWidgets('greets by the time of day', (tester) async {
    for (final (hour, greeting) in [
      (8, _l10n.goodMorning),
      (17, _l10n.goodEvening),
      (23, _l10n.goodNight),
    ]) {
      await TestApp(now: DateTime(2026, 3, 10, hour)).pump(tester);
      expect(find.text(greeting), findsOneWidget);
    }
  });

  testWidgets('after Isha the strip marks tomorrow\'s Fajr', (tester) async {
    _tall(tester);
    await TestApp(
      settings: _withCity,
      now: _after(PrayerTime.isha),
    ).pump(tester);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('next-in-strip')),
        matching: find.text(_l10n.prayerFajr),
      ),
      findsOneWidget,
    );
  });

  testWidgets('rings and the dhikr of the day lead on', (tester) async {
    _tall(tester);
    await TestApp().pump(tester);
    await tester.tap(find.byType(TodayCard));
    await tester.pumpAndSettle();
    expect(find.byType(ProgressScreen), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DhikrText));
    await tester.pumpAndSettle();
    expect(find.byType(DhikrScreen), findsOneWidget);
  });

  testWidgets('senior mode keeps home simple but keeps the calendar', (
    tester,
  ) async {
    _tall(tester);
    await TestApp(
      settings: const AppSettings(onboarded: true, seniorMode: true),
    ).pump(tester);
    expect(find.byType(TodayCard), findsNothing);
    expect(find.byType(DhikrText), findsNothing);
    await tester.tap(find.text(_l10n.yourDays));
    await tester.pumpAndSettle();
    expect(find.byType(ProgressScreen), findsOneWidget);
  });

  testWidgets('the next prayer is one sentence and the chosen city leads', (
    tester,
  ) async {
    _tall(tester);
    final semantics = tester.ensureSemantics();
    await TestApp(settings: _withCity).pump(tester);
    await tester.tap(find.text(_l10n.nextPrayerTitle));
    await tester.pumpAndSettle();
    expect(find.byType(PrayerTimesScreen), findsOneWidget);
    expect(
      find.bySemanticsLabel(
        RegExp('^${_l10n.nextPrayerTitle}: .+ الساعة .+، بعد .+'),
      ),
      findsOneWidget,
    );

    await tester.tap(find.byTooltip(_l10n.changeCity));
    await tester.pumpAndSettle();
    final first = find.descendant(
      of: find.byType(CityScreen),
      matching: find.byType(ListTile),
    );
    expect(tester.widget<ListTile>(first.first).selected, isTrue);
    expect(
      find.descendant(of: first.first, matching: find.text(cairo.city.nameAr)),
      findsOneWidget,
    );
    semantics.dispose();
  });
}
