import 'package:adhkari/app/router.dart';
import 'package:adhkari/core/hijri.dart';
import 'package:adhkari/core/library_api.dart';
import 'package:adhkari/core/prayer_times.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/dhikr/dhikr_screen.dart';
import 'package:adhkari/features/season/open_surah.dart';
import 'package:adhkari/features/season/season_card.dart';
import 'package:adhkari/features/settings/settings_pages.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app.dart';

final _ar = lookupAppLocalizations(const Locale('ar'));

/// A Friday far from Ramadan, and a day in the Ramadan of 2027.
final _friday = DateTime(2027, 1, 8, 12);
final DateTime _ramadan = () {
  var day = DateTime(2027, 1, 1, 12);
  while (hijriDateOf(day).month != 9) {
    day = DateTime(day.year, day.month, day.day + 1, 12);
  }
  return day;
}();

final _withCity = AppSettings(onboarded: true, prayer: cairo);

void _tall(WidgetTester tester) {
  tester.view.physicalSize = const Size(412, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadAppFonts);

  testWidgets('no card on an ordinary day, or when turned off', (tester) async {
    _tall(tester);
    await TestApp(
      now: DateTime(2027, 1, 5, 12),
      settings: _withCity,
    ).pump(tester);
    expect(find.text(_ar.seasonFriday), findsNothing);
    await TestApp(
      now: _ramadan,
      settings: _withCity.copyWith(
        seasons: const SeasonSettings(enabled: false),
      ),
    ).pump(tester);
    expect(find.text(_ar.seasonIftarAt), findsNothing);
  });

  testWidgets('before Ramadan a quiet card can start it a day sooner', (
    tester,
  ) async {
    _tall(tester);
    final app = TestApp(
      now: DateTime(_ramadan.year, _ramadan.month, _ramadan.day - 1, 12),
      settings: _withCity,
    );
    await app.pump(tester);
    expect(find.text(_ar.seasonRamadanSoon), findsOneWidget);
    await _tap(tester, find.text(_ar.seasonFixDate));
    await _tap(tester, find.byTooltip(_ar.hijriLater));
    expect(find.text(_ar.seasonIftarAt), findsOneWidget);
    expect(find.text(_ar.seasonRamadanSoon), findsNothing);
  });

  testWidgets('the Eid after Ramadan can correct the date', (tester) async {
    _tall(tester);
    var day = _ramadan;
    while (hijriDateOf(day).month == 9) {
      day = DateTime(day.year, day.month, day.day + 1, 12);
    }
    await TestApp(now: day, settings: _withCity).pump(tester);
    expect(find.text(_ar.seasonEidFitr), findsOneWidget);
    await _tap(tester, find.text(_ar.seasonFixDate));
    await _tap(tester, find.byTooltip(_ar.hijriEarlier));
    expect(find.text(_ar.seasonIftarAt), findsOneWidget);
    expect(find.text(_ar.seasonEidFitr), findsNothing);
  });

  testWidgets('the card of Friday drops the notice of its picture', (
    tester,
  ) async {
    _tall(tester);
    final quiet = _withCity.copyWith(nudgeOfferDone: true);
    await TestApp(now: _friday, settings: quiet).pump(tester);
    expect(find.text(_ar.homeNoticeFriday), findsNothing);
    final off = TestApp(
      now: _friday,
      settings: quiet.copyWith(seasons: const SeasonSettings(enabled: false)),
    );
    await off.kill(tester);
    await off.pump(tester);
    expect(find.text(_ar.homeNoticeFriday), findsOneWidget);
  });

  testWidgets('the two Friday reminders stand together, each named', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(412, 6000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final app = TestApp(settings: _withCity);
    app.reminders.allowed = true;
    await app.pump(tester);
    GoRouter.of(tester.element(find.byType(NavigationBar)))
        .go(AppRoutes.reminders);
    await tester.pumpAndSettle();
    expect(find.text(_ar.fridayTitle), findsOneWidget);
    await _tap(tester, find.text(_ar.seasonFridaySwitch));
    final stored = await AppSettings.load(app.db);
    expect(stored.seasons.friday, isTrue);
    expect(stored.nudges.friday, isFalse);
  });

  testWidgets('Friday opens its records and offers the reminder once', (
    tester,
  ) async {
    _tall(tester);
    final app = TestApp(now: _friday, settings: _withCity);
    app.reminders.allowed = true;
    await app.pump(tester);
    expect(find.text(_ar.seasonFriday), findsOneWidget);
    // There is no reader of the Quran yet.
    expect(find.text(_ar.seasonKahf), findsNothing);

    await _tap(tester, find.text(_ar.seasonFridayOffer));
    var stored = await AppSettings.load(app.db);
    expect(stored.seasons.friday, isTrue);
    expect(stored.seasons.suhoor, isFalse);
    expect(find.text(_ar.seasonFridayOffer), findsNothing);
    stored = await AppSettings.load(app.db);
    expect(stored.seasons.fridayAsked, isTrue);

    await _tap(tester, find.text(_ar.seasonFridayAdhkar));
    await _tap(tester, find.text(devContent.byId(fridayIds.first)!.text));
    expect(find.byType(DhikrScreen), findsOneWidget);
  });

  testWidgets('with a reader, Friday opens al-Kahf', (tester) async {
    _tall(tester);
    final opened = <int>[];
    await TestApp(
      now: _friday,
      settings: _withCity,
      extra: [
        libraryUrlProvider.overrideWithValue(null),
        openSurahProvider.overrideWithValue((_, surah) => opened.add(surah)),
      ],
    ).pump(tester);
    await _tap(tester, find.text(_ar.seasonKahf));
    expect(opened, [18]);
  });

  testWidgets('Ramadan counts down, and a no is remembered', (tester) async {
    _tall(tester);
    final app = TestApp(now: _ramadan, settings: _withCity);
    await app.pump(tester);
    expect(find.text(_ar.seasonIftarAt), findsOneWidget);
    await _tap(tester, find.text(_ar.seasonNoThanks));
    final stored = await AppSettings.load(app.db);
    expect(stored.seasons.ramadanAsked, isTrue);
    expect(stored.seasons.anyReminder, isFalse);
    expect(find.text(_ar.seasonRamadanOffer), findsNothing);
    await _tap(tester, find.text(_ar.seasonFastingAdhkar));
    expect(find.text(devContent.byId(fastingIds.first)!.text), findsOneWidget);
  });

  testWidgets('at night the countdown is to fajr', (tester) async {
    _tall(tester);
    final maghrib = cairo.timesOn(_ramadan)[PrayerTime.maghrib]!;
    await TestApp(
      now: maghrib.add(const Duration(minutes: 1)),
      settings: _withCity,
    ).pump(tester);
    expect(find.text(_ar.seasonImsakAt), findsOneWidget);
    expect(find.text(_ar.seasonIftarAt), findsNothing);
  });

  testWidgets('the date can be corrected from the card', (tester) async {
    _tall(tester);
    final app = TestApp(now: _ramadan, settings: _withCity);
    await app.pump(tester);
    await _tap(tester, find.text(_ar.seasonFixDate));
    expect(find.byType(HijriAdjuster), findsOneWidget);
    await _tap(tester, find.byTooltip(_ar.hijriLater));
    final stored = await AppSettings.load(app.db);
    expect(stored.hijriAdjustment, 1);
  });

  testWidgets('without a city Ramadan invites to choose one', (tester) async {
    _tall(tester);
    await TestApp(now: _ramadan).pump(tester);
    expect(find.text(_ar.seasonNoCity), findsOneWidget);
    expect(find.text(_ar.seasonRamadanOffer), findsNothing);
    await _tap(tester, find.text(_ar.seasonChooseCity));
    expect(find.byType(TextField), findsOneWidget);
  });

  testWidgets('the settings turn each reminder and the whole of it', (
    tester,
  ) async {
    _tall(tester);
    final app = TestApp(settings: _withCity);
    app.reminders.allowed = true;
    await app.pump(tester);
    GoRouter.of(tester.element(find.byType(NavigationBar)))
        .go(AppRoutes.settingsDay);
    await tester.pumpAndSettle();
    await _tap(tester, find.text(_ar.seasonSuhoorSwitch));
    await _tap(tester, find.text(_ar.seasonWhen));
    await _tap(tester, find.text(_ar.seasonBefore('٩٠')));
    var stored = await AppSettings.load(app.db);
    expect(stored.seasons.suhoor, isTrue);
    expect(stored.seasons.suhoorBefore, 90);
    await _tap(tester, find.text(_ar.seasonSwitch));
    stored = await AppSettings.load(app.db);
    expect(stored.seasons.enabled, isFalse);
    expect(find.text(_ar.seasonSuhoorSwitch), findsNothing);
  });

  for (final language in AppLanguage.values) {
    for (final theme in [ThemeMode.light, ThemeMode.dark]) {
      testWidgets('is readable and easy to tap (${language.code}, '
          '${theme.name})', (tester) async {
        // Tall enough for the whole card to be clear of the dock.
        tester.view.physicalSize = const Size(600, 3000);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final semantics = tester.ensureSemantics();
        final settings = _withCity.copyWith(
          language: language,
          themeMode: theme,
        );
        for (final now in [_friday, _ramadan]) {
          final app = TestApp(
            now: now,
            settings: settings,
            extra: [
              libraryUrlProvider.overrideWithValue(null),
              openSurahProvider.overrideWithValue((_, _) {}),
            ],
          );
          await app.kill(tester);
          await app.pump(tester);
          await expectLater(tester, meetsGuideline(textContrastGuideline));
          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        }
        semantics.dispose();
      });
      for (final senior in [false, true]) {
        testWidgets('fits a small screen at 200% (${language.code}, '
            '${theme.name}${senior ? ', senior' : ''})', (tester) async {
          useSmallScreen(tester, textScale: 2);
          final l10n = lookupAppLocalizations(language.locale);
          final settings = AppSettings(
            onboarded: true,
            language: language,
            themeMode: theme,
            seniorMode: senior,
          );
          // With a city and without, on a Friday and in Ramadan.
          for (final (now, city) in [
            (_friday, true),
            (_ramadan, true),
            (_ramadan, false),
          ]) {
            await TestApp(
              now: now,
              settings: city ? settings.copyWith(prayer: cairo) : settings,
              extra: [
                libraryUrlProvider.overrideWithValue(null),
                openSurahProvider.overrideWithValue((_, _) {}),
              ],
            ).pump(tester);
            final last = now == _friday
                ? l10n.seasonFridayOffer
                : city
                ? l10n.seasonRamadanOffer
                : l10n.seasonFixDate;
            await tester.scrollUntilVisible(
              find.text(last),
              120,
              scrollable: find.byType(Scrollable).first,
            );
            await tester.pumpAndSettle();
          }
          GoRouter.of(tester.element(find.byType(NavigationBar)))
              .go(AppRoutes.settingsDay);
          await tester.pumpAndSettle();
          await tester.scrollUntilVisible(
            find.text(l10n.seasonFridaySwitch),
            150,
            scrollable: find.byType(Scrollable).first,
          );
        });
      }
    }
  }
}
