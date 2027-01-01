import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:adhkari/features/reminders/adhan_button.dart';
import 'package:adhkari/app/router.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/app/labels.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/prayer_times.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/dhikr/dhikr_screen.dart';
import 'package:adhkari/features/dhikr/dhikr_text.dart';
import 'package:adhkari/features/home/next_prayer_card.dart';
import 'package:adhkari/features/home/hero_card.dart';
import 'package:adhkari/features/home/today_card.dart';
import 'package:adhkari/features/library/library_screen.dart';
import 'package:adhkari/features/my_wird/my_wird_screen.dart';
import 'package:adhkari/features/prayer/city_screen.dart';
import 'package:adhkari/features/prayer/countdown.dart';
import 'package:adhkari/features/prayer/prayer_times_screen.dart';
import 'package:adhkari/features/progress/progress_screen.dart';
import 'package:adhkari/features/qibla/qibla_screen.dart';
import 'package:adhkari/features/reminders/reminders_screen.dart';
import 'package:adhkari/features/session/session_screen.dart';
import 'package:adhkari/features/share/app_share_sheet.dart';
import 'package:adhkari/features/share_today/share_today_card.dart';
import 'package:adhkari/features/share_today/shares_card.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app.dart';

/// The labels in Arabic, to compare with what is on the screen.
final _l10n = lookupAppLocalizations(const Locale('ar'));

final _withCity = AppSettings(onboarded: true, prayer: cairo);

void _tall(WidgetTester tester) {
  tester.view.physicalSize = const Size(412, 3000);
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

  for (final (scale, rows) in [(1.0, 1), (2.0, 2)]) {
    testWidgets('the six times stand in $rows even rows', (tester) async {
      tester.view.physicalSize = const Size(360, 2000);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await TestApp(settings: _withCity).pump(tester);
      final times = [
        for (final time in PrayerTime.values)
          tester.getTopLeft(
            find
                .descendant(
                  of: find.byType(NextPrayerCard),
                  matching: find.text(_l10n.prayerName(time)),
                )
                .last,
          ),
      ];
      // Tops differ by a little where a name was made smaller.
      final lines = {for (final at in times) (at.dy / 20).round()};
      expect(lines, hasLength(rows));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('the bell of the adhan says its state and is easy to hit', (
    tester,
  ) async {
    _tall(tester);
    for (final (alerts, label) in [
      (const PrayerAlerts(), _l10n.adhanButtonOff),
      (const PrayerAlerts().withAdhan(true), _l10n.adhanButtonOn),
    ]) {
      await TestApp(settings: _withCity.copyWith(prayerAlerts: alerts))
          .pump(tester);
      final bell = find.byType(AdhanButton);
      final size = tester.getSize(bell);
      expect(size.width >= 48 && size.height >= 48, isTrue);
      expect(find.byTooltip(label), findsOneWidget);
    }
  });

  testWidgets('Hanafi Asr shows only to who has it on, to switch it off', (
    tester,
  ) async {
    _tall(tester);
    final app = TestApp(
      settings: _withCity.copyWith(prayer: cairo.copyWith(hanafi: true)),
    );
    await app.pump(tester);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(NavigationBar)),
    );
    container.read(routerProvider).push(AppRoutes.prayerTimes).ignore();
    await tester.pumpAndSettle();
    final row = find.text(_l10n.hanafiAsr);
    await tester.scrollUntilVisible(
      row,
      200,
      scrollable: find.byType(Scrollable).hitTestable().first,
    );
    await tester.ensureVisible(row);
    await tester.pumpAndSettle();
    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(container.read(settingsProvider).prayer!.hanafi, isFalse);
    expect(row, findsNothing);
  });

  testWidgets('rings and the suggested dhikr lead on', (tester) async {
    _tall(tester);
    await TestApp().pump(tester);
    // Every wird has a ring that opens it.
    for (final kind in WirdKind.values) {
      expect(find.byKey(ValueKey('ring-${kind.name}')), findsOneWidget);
    }
    await tester.tap(find.byKey(const ValueKey('ring-sleep')));
    await tester.pumpAndSettle();
    expect(
      tester.widget<SessionScreen>(find.byType(SessionScreen)).kind,
      WirdKind.sleep,
    );
    GoRouter.of(tester.element(find.byType(SessionScreen))).pop();
    await tester.pumpAndSettle();
    await tester.tap(find.text(_l10n.yourDays));
    await tester.pumpAndSettle();
    expect(find.byType(ProgressScreen), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(SharePreview));
    await tester.pumpAndSettle();
    expect(find.byType(DhikrScreen), findsOneWidget);
  });

  testWidgets('senior mode keeps home simple but keeps the calendar', (
    tester,
  ) async {
    _tall(tester);
    // Its day falls in Ramadan, whose card makes the page longer still.
    tester.view.physicalSize = const Size(412, 3600);
    await TestApp(
      settings: const AppSettings(onboarded: true, seniorMode: true),
    ).pump(tester);
    // The wirds are rows with their full names, the only way to them.
    expect(
      find.descendant(
        of: find.byType(TodayCard),
        matching: find.text(_l10n.wirdWaking),
      ),
      findsOneWidget,
    );
    expect(find.byType(DhikrText), findsNothing);
    await tester.ensureVisible(find.text(_l10n.yourDays));
    await tester.pumpAndSettle();
    await tester.tap(find.text(_l10n.yourDays));
    await tester.pumpAndSettle();
    expect(find.byType(ProgressScreen), findsOneWidget);
  });

  testWidgets('a finished wird is shown as done, not by color alone', (
    tester,
  ) async {
    _tall(tester);
    final semantics = tester.ensureSemantics();
    final app = TestApp();
    for (final d in devContent.of(WirdKind.morning)) {
      await app.db.saveStep(
        day: '2026-03-10',
        kind: WirdKind.morning,
        dhikrId: d.id,
        count: d.repeat,
        skipped: false,
        currentId: d.id,
      );
    }
    await app.db.markCompleted('2026-03-10', WirdKind.morning, app.now);
    await app.pump(tester);
    expect(find.byKey(const ValueKey('done-morning')), findsOneWidget);
    expect(find.byKey(const ValueKey('done-evening')), findsNothing);
    expect(
      find.bySemanticsLabel(_l10n.wirdDone(_l10n.wirdMorning)),
      findsWidgets,
    );
    // The hero fills its ring and offers no time-limited start.
    expect(
      tester
          .widget<ProgressRing>(
            find.descendant(
              of: find.byType(HeroCard),
              matching: find.byType(ProgressRing),
            ),
          )
          .value,
      1,
    );
    expect(find.text(_l10n.homeLineDone), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(HeroCard),
        matching: find.byType(FilledButton),
      ),
      findsNothing,
    );
    // Reading it again starts from the first dhikr, and it stays finished.
    await tester.tap(find.text(_l10n.readAgain));
    await tester.pumpAndSettle();
    expect(find.byType(SessionScreen), findsOneWidget);
    expect(find.text(_l10n.wirdDone(_l10n.wirdMorning)), findsNothing);
    GoRouter.of(tester.element(find.byType(SessionScreen))).pop();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('done-morning')), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('the shortcuts lead to what is not a wird', (tester) async {
    _tall(tester);
    await TestApp().pump(tester);
    for (final chapter in [Chapter.best, Chapter.quranDuas]) {
      final name = _l10n.chapterName(chapter);
      await tester.tap(find.text(name));
      await tester.pumpAndSettle();
      expect(find.byType(ChapterScreen), findsOneWidget);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
    }
    for (final (name, screen) in [
      (_l10n.myWird, MyWirdScreen),
      (_l10n.qibla, QiblaScreen),
    ]) {
      await tester.tap(find.text(name));
      await tester.pumpAndSettle();
      expect(find.byType(screen), findsOneWidget);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
    }
    expect(find.text(_l10n.wirdSleep), findsNothing);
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

  testWidgets('the wird button is there on opening the app', (tester) async {
    tester.view.physicalSize = const Size(412, 892);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    // With the tallest things above and under it: a notice and a city.
    await TestApp(settings: _withCity).pump(tester);
    final button = tester.getRect(
      find.widgetWithText(FilledButton, _l10n.start),
    );
    expect(button.bottom, lessThan(892 - 100));
  });

  testWidgets('the hero speaks of where the wird stands', (tester) async {
    _tall(tester);
    final app = TestApp();
    await app.pump(tester);
    expect(find.text(_l10n.homeLineMorning), findsOneWidget);
    final first = devContent.of(WirdKind.morning).first;
    await app.db.saveStep(
      day: '2026-03-10',
      kind: WirdKind.morning,
      dhikrId: first.id,
      count: first.repeat,
      skipped: false,
      currentId: first.id,
    );
    await tester.pumpAndSettle();
    expect(find.text(_l10n.homeLineMiddle), findsOneWidget);
    expect(find.text(_l10n.resume), findsOneWidget);
  });

  testWidgets('one notice, which stays away for the day once closed', (
    tester,
  ) async {
    _tall(tester);
    final app = TestApp(
      settings: const AppSettings(onboarded: true, nudgeOfferDone: true),
    );
    await app.pump(tester);
    final close = find.byTooltip(_l10n.blockedNoticeDismiss);
    expect(close, findsOneWidget);
    await tester.tap(close);
    await tester.pumpAndSettle();
    expect(close, findsNothing);
    expect((await AppSettings.load(app.db)).noticeDay, '2026-03-10');
  });

  testWidgets('the home screen goes from today to what leads elsewhere', (
    tester,
  ) async {
    _tall(tester);
    await TestApp(settings: _withCity).pump(tester);
    final order = [
      find.byType(HeroCard),
      find.byType(TodayCard),
      find.byType(NextPrayerCard),
      find.byType(ShareTodayCard),
      find.byType(SharesCard),
      find.text(_l10n.quickAccess),
    ];
    final tops = [for (final part in order) tester.getTopLeft(part).dy];
    expect(tops, [...tops]..sort());
  });

  testWidgets('a notice leads to its place', (tester) async {
    _tall(tester);
    await TestApp().pump(tester);
    await tester.tap(find.text(_l10n.offerNudges));
    await tester.pumpAndSettle();
    expect(find.byType(RemindersScreen), findsOneWidget);
  });

  testWidgets('the shares card invites, then counts without a zero', (
    tester,
  ) async {
    _tall(tester);
    final semantics = tester.ensureSemantics();
    await TestApp().pump(tester);
    expect(find.text(_l10n.homeSharesInvite), findsOneWidget);
    expect(find.text(_l10n.homeSharesTotal), findsNothing);
    expect(find.text('٠'), findsNothing);
    await tester.pumpWidget(const SizedBox());

    // Shared before, not yet today: the total alone.
    await TestApp(
      settings: const AppSettings(
        onboarded: true,
        shareStats: ShareStats(total: 7, lastDay: '2026-03-09', onLastDay: 1),
      ),
    ).pump(tester);
    expect(find.text(_l10n.homeSharesTotal), findsOneWidget);
    expect(
      find.bySemanticsLabel(RegExp('^${_l10n.homeSharesToday}:')),
      findsNothing,
    );
    expect(find.text(_l10n.homeSharesInvite), findsNothing);
    await tester.pumpWidget(const SizedBox());

    await TestApp(
      settings: const AppSettings(
        onboarded: true,
        shareStats: ShareStats(total: 7, lastDay: '2026-03-10', onLastDay: 2),
      ),
    ).pump(tester);
    expect(
      find.bySemanticsLabel('${_l10n.homeSharesToday}: ٢'),
      findsOneWidget,
    );
    // The app itself is offered in the same card.
    await tester.tap(find.byType(DailyAppOffer));
    await tester.pumpAndSettle();
    expect(find.byType(AppShareSheet), findsOneWidget);
    semantics.dispose();
  });
}
