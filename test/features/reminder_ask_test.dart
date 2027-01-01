import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/labels.dart';
import 'package:adhkari/app/router.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/prayer_times.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/home/home_screen.dart';
import 'package:adhkari/features/prayer/city_screen.dart';
import 'package:adhkari/features/prayer/prayer_times_screen.dart';
import 'package:adhkari/features/reminders/link_opener.dart';
import 'package:adhkari/features/reminders/notification_target.dart';
import 'package:adhkari/features/reminders/on_time.dart';
import 'package:adhkari/features/reminders/reminder_ask.dart';
import 'package:adhkari/features/reminders/reminder_kinds.dart';
import 'package:adhkari/features/suggestions/welcome_dialog.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app.dart';

final _l10n = lookupAppLocalizations(const Locale('ar'));

final _sheet = find.byType(ReminderAskSheet);
final _enable = find.widgetWithText(FilledButton, _l10n.askEnable);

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

ProviderContainer _container(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(Navigator).first));

Future<void> _go(WidgetTester tester, String route) async {
  _container(tester).read(routerProvider).push(route).ignore();
  await tester.pumpAndSettle();
}

Future<void> _chooseMansoura(WidgetTester tester) async {
  expect(find.byType(CityScreen), findsOneWidget);
  await tester.enterText(find.byType(TextField), 'المنصوره');
  await tester.pumpAndSettle();
  await _tap(tester, find.text('المنصورة'));
}

/// Through the introduction to the reminders step.
Future<TestApp> _introduction(WidgetTester tester) async {
  _tall(tester);
  final app = TestApp(settings: const AppSettings(), ask: true, welcome: true);
  await app.pump(tester);
  await _tap(tester, find.text(_l10n.next));
  await _tap(tester, find.text(_l10n.next));
  return app;
}

void main() {
  group('introduction', () {
    testWidgets('asks for a city when prayer times are chosen', (tester) async {
      final app = await _introduction(tester);
      await _tap(tester, _enable);
      expect(app.reminders.requests, 1);
      await _chooseMansoura(tester);
      await _tap(tester, find.text(_l10n.start));
      final stored = await AppSettings.load(app.db);
      expect(stored.prayer!.city.name, 'El Mansura');
      expect(stored.prayerAlerts.enabled, isTrue);
      expect(_sheet, findsNothing);
    });

    testWidgets('without a city the prayer alerts wait for one', (
      tester,
    ) async {
      final app = await _introduction(tester);
      await _tap(tester, _enable);
      await _tap(tester, find.byType(BackButton));
      expect(find.text(_l10n.introReadyTitle), findsOneWidget);
      final stored = await AppSettings.load(app.db);
      // Chosen, and waiting for a city: nothing is planned without one.
      expect(stored.prayer, isNull);
      expect(stored.prayerAlerts.enabled, isTrue);
      expect(stored.nudges.enabled, isTrue);
    });

    testWidgets('a refusal keeps the choices and says so at home', (
      tester,
    ) async {
      _tall(tester);
      final app = TestApp(settings: const AppSettings(), ask: true)
        ..reminders.grants = false;
      await app.pump(tester);
      await _tap(tester, find.text(_l10n.next));
      await _tap(tester, find.text(_l10n.next));
      await _tap(tester, find.text(_l10n.askPrayer));
      await _tap(tester, _enable);
      // The city for the after-prayer adhkar.
      await _tap(tester, find.byType(BackButton));
      await _tap(tester, find.text(_l10n.start));
      expect(_sheet, findsNothing);
      expect(find.text(_l10n.blockedNotice), findsOneWidget);
      final stored = await AppSettings.load(app.db);
      expect(stored.reminders[WirdKind.morning]!.enabled, isTrue);
    });

    testWidgets('not now changes nothing and is not asked again', (
      tester,
    ) async {
      final app = await _introduction(tester);
      await _tap(tester, find.text(_l10n.notNow));
      await _tap(tester, find.text(_l10n.start));
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(_sheet, findsNothing);
      expect(app.reminders.requests, 0);
      final stored = await AppSettings.load(app.db);
      expect(stored.offerSeen, AppSettings.offerVersion);
      expect(stored.nudges.enabled, isFalse);
      expect(find.text(_l10n.blockedNotice), findsNothing);
    });

    testWidgets('skipping leads to one ask on the home screen', (tester) async {
      _tall(tester);
      final app = TestApp(settings: const AppSettings(), ask: true);
      await app.pump(tester);
      await _tap(tester, find.text(_l10n.skipIntro));
      expect(_sheet, findsOneWidget);
      expect(app.reminders.requests, 0);
      await _tap(tester, find.text(_l10n.notNow));
      expect(_sheet, findsNothing);
      await app.kill(tester);
      await app.pump(tester);
      expect(_sheet, findsNothing);
    });
  });

  group('the one-time sheet', () {
    testWidgets('comes before the welcome card, which waits', (tester) async {
      _tall(tester);
      final app = TestApp(ask: true, welcome: true);
      await app.pump(tester);
      expect(_sheet, findsOneWidget);
      expect(find.byType(WelcomeDialog), findsNothing);
      await _tap(tester, find.text(_l10n.notNow));
      expect(find.byType(WelcomeDialog), findsNothing);

      await app.kill(tester);
      // As the next start of the app would read it.
      final next = TestApp(
        db: app.db,
        ask: true,
        welcome: true,
        settings: await AppSettings.load(app.db),
      );
      await next.pump(tester);
      expect(_sheet, findsNothing);
      expect(find.byType(WelcomeDialog), findsOneWidget);
    });

    testWidgets('starts with everything on and keeps the chosen times', (
      tester,
    ) async {
      _tall(tester);
      final app = TestApp(
        ask: true,
        settings: const AppSettings(
          onboarded: true,
          reminders: {
            WirdKind.morning: ReminderSetting(minute: 300),
            WirdKind.evening: ReminderSetting(minute: 1000),
            WirdKind.sleep: ReminderSetting(minute: 1300, enabled: true),
          },
        ),
      );
      await app.pump(tester);
      bool value(String title) => tester
          .widget<SwitchListTile>(find.widgetWithText(SwitchListTile, title))
          .value;
      expect(value(_l10n.wirdName(WirdKind.morning)), isTrue);
      expect(value(_l10n.wirdName(WirdKind.sleep)), isTrue);
      expect(value(_l10n.askPrayer), isTrue);
      await _tap(
        tester,
        find.widgetWithText(SwitchListTile, _l10n.wirdName(WirdKind.morning)),
      );
      await _tap(tester, _enable);
      expect(app.reminders.requests, 1);
      // The cities open for the prayers.
      await _tap(tester, find.byType(BackButton));
      final stored = await AppSettings.load(app.db);
      expect(stored.reminders[WirdKind.sleep]!.enabled, isTrue);
      expect(stored.reminders[WirdKind.sleep]!.minute, 1300);
      expect(stored.reminders[WirdKind.morning]!.enabled, isFalse);
      expect(stored.reminders[WirdKind.morning]!.minute, 300);
      expect(stored.nudges.perDay, NudgeSettings.defaultPerDay);
      expect(stored.offerSeen, AppSettings.offerVersion);
    });

    testWidgets('stays away when muted or when all is well', (tester) async {
      await TestApp(
        ask: true,
        settings: const AppSettings(onboarded: true, muted: true),
      ).pump(tester);
      expect(_sheet, findsNothing);

      final fine = TestApp(
        ask: true,
        settings: withPreset(
          const AppSettings(onboarded: true),
          ReminderPreset.many,
          devContent,
        ),
      )..reminders.allowed = true;
      await fine.pump(tester);
      expect(_sheet, findsNothing);
      expect(
        (await AppSettings.load(fine.db)).offerSeen,
        AppSettings.offerVersion,
      );
    });

    testWidgets('stays away after a notification, which also closes it', (
      tester,
    ) async {
      final app = TestApp(ask: true, launch: const PrayerTarget());
      await app.pump(tester);
      expect(_sheet, findsNothing);
      expect(find.byType(PrayerTimesScreen), findsOneWidget);
      expect((await AppSettings.load(app.db)).offerSeen, 0);

      final running = TestApp(ask: true);
      await running.pump(tester);
      expect(_sheet, findsOneWidget);
      _container(tester).read(linkOpenerProvider).open(const PrayerTarget());
      await tester.pumpAndSettle();
      expect(_sheet, findsNothing);
      expect(find.byType(PrayerTimesScreen), findsOneWidget);
    });
  });

  testWidgets('the blocked notice opens the settings and can be hidden', (
    tester,
  ) async {
    _tall(tester);
    final app = TestApp(
      settings: const AppSettings(
        onboarded: true,
        nudges: NudgeSettings(enabled: true),
      ),
    )..reminders.grants = false;
    await app.pump(tester);
    await _tap(tester, find.text(_l10n.blockedNotice));
    expect(app.reminders.requests, 1);
    expect(app.reminders.settingsOpened, 1);
    // Back from the settings with the permission.
    app.reminders.allowed = true;
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pumpAndSettle();
    expect(find.text(_l10n.blockedNotice), findsNothing);

    app.reminders.allowed = false;
    await app.kill(tester);
    await app.pump(tester);
    await _tap(tester, find.byTooltip(_l10n.blockedNoticeDismiss));
    expect(find.text(_l10n.blockedNotice), findsNothing);
    expect((await AppSettings.load(app.db)).blockedNoticeDone, isTrue);
  });

  group('alerts on time', () {
    TestApp late({bool alerts = true}) =>
        TestApp(
            settings: AppSettings(
              onboarded: true,
              offerSeen: AppSettings.offerVersion,
              prayer: cairo,
              prayerAlerts: PrayerAlerts(enabled: alerts),
            ),
          )
          ..reminders.allowed = true
          ..reminders.exact = false;

    testWidgets('the home notice opens the permission, then goes', (
      tester,
    ) async {
      _tall(tester);
      final app = late();
      await app.pump(tester);
      await _tap(tester, find.text(_l10n.onTimeNotice));
      expect(app.reminders.exactRequests, 1);
      expect(find.text(_l10n.onTimeNotice), findsNothing);
    });

    testWidgets('the home notice can be hidden for good', (tester) async {
      _tall(tester);
      final app = late();
      await app.pump(tester);
      await _tap(tester, find.byTooltip(_l10n.blockedNoticeDismiss));
      expect(find.text(_l10n.onTimeNotice), findsNothing);
      expect((await AppSettings.load(app.db)).onTimeNoticeDone, isTrue);
    });

    testWidgets('both screens offer it until it is allowed', (tester) async {
      _tall(tester);
      final app = late();
      await app.pump(tester);
      for (final route in [AppRoutes.prayerTimes, AppRoutes.reminders]) {
        app.reminders.exact = false;
        _container(tester).invalidate(exactAlarmsAllowedProvider);
        await _go(tester, route);
        await _tap(tester, find.text(_l10n.onTimeAllow).last);
        expect(find.text(_l10n.onTimeTitle), findsNothing);
      }
      expect(app.reminders.exactRequests, 2);
    });

    testWidgets('nothing is said without prayer alerts', (tester) async {
      _tall(tester);
      await late(alerts: false).pump(tester);
      expect(find.text(_l10n.onTimeNotice), findsNothing);
      await _go(tester, AppRoutes.reminders);
      expect(find.text(_l10n.onTimeTitle), findsNothing);
    });
  });

  group('prayer alerts', () {
    final switchTile = find.widgetWithText(
      SwitchListTile,
      _l10n.prayerAlertsSwitch,
    );

    testWidgets('need a city, chosen on the way', (tester) async {
      _tall(tester);
      final app = TestApp()..reminders.allowed = true;
      await app.pump(tester);
      await _go(tester, AppRoutes.reminders);
      await _tap(tester, switchTile);
      await _tap(tester, find.byType(BackButton));
      expect(tester.widget<SwitchListTile>(switchTile).value, isFalse);
      await _tap(tester, switchTile);
      await _chooseMansoura(tester);
      expect(tester.widget<SwitchListTile>(switchTile).value, isTrue);

      await _tap(tester, find.text(_l10n.prayerAlertWhen));
      await _tap(tester, find.text(_l10n.prayerAlertBefore(10, '١٠')));
      await _tap(
        tester,
        find.widgetWithText(CheckboxListTile, _l10n.prayerAsr),
      );
      final stored = await AppSettings.load(app.db);
      expect(stored.prayerAlerts.before, 10);
      expect(stored.prayerAlerts.prayers, isNot(contains(PrayerTime.asr)));
    });

    testWidgets('ask for the permission first', (tester) async {
      _tall(tester);
      final app = TestApp(
        settings: AppSettings(onboarded: true, prayer: cairo),
      );
      await app.pump(tester);
      await _go(tester, AppRoutes.reminders);
      expect(find.text(_l10n.nothingArrives), findsOneWidget);
      await _tap(tester, switchTile);
      expect(find.text(_l10n.permissionWhyPrayer), findsOneWidget);
      await _tap(tester, find.text(_l10n.allow).last);
      expect(app.reminders.requests, 1);
      expect((await AppSettings.load(app.db)).prayerAlerts.enabled, isTrue);
    });

    testWidgets('a bell for each prayer, and removing the city stops them', (
      tester,
    ) async {
      _tall(tester);
      final app = TestApp(settings: AppSettings(onboarded: true, prayer: cairo))
        ..reminders.allowed = true;
      await app.pump(tester);
      await _go(tester, AppRoutes.prayerTimes);
      // One for each prayer, and the way to the adhan at the top.
      expect(find.byIcon(AppIcons.bellOff), findsNWidgets(6));
      await _tap(
        tester,
        find.byTooltip(_l10n.prayerAlertOff(_l10n.prayerMaghrib)),
      );
      var stored = await AppSettings.load(app.db);
      expect(stored.prayerAlerts.enabled, isTrue);
      expect(stored.prayerAlerts.prayers, {PrayerTime.maghrib});
      expect(find.byIcon(AppIcons.bellActive), findsOneWidget);
      await _tap(tester, find.text(_l10n.removeCity));
      stored = await AppSettings.load(app.db);
      expect(stored.prayerAlerts.enabled, isFalse);
    });
  });

  group('fits a small phone with large text, and is accessible', () {
    for (final language in AppLanguage.values) {
      for (final theme in [ThemeMode.dark, ThemeMode.light]) {
        final l10n = lookupAppLocalizations(language.locale);
        final settings = AppSettings(
          onboarded: true,
          language: language,
          themeMode: theme,
          prayer: cairo,
          prayerAlerts: const PrayerAlerts(enabled: true, before: 15),
          nudges: const NudgeSettings(enabled: true),
          // The day of the test falls in Ramadan. Its card would be measured
          // half under the dock; season_card_test measures it whole.
          seasons: const SeasonSettings(enabled: false),
        );
        for (final large in [true, false]) {
          final name =
              '${language.code} ${theme.name} ${large ? 'large' : 'normal'}';
          testWidgets(name, (tester) async {
            void size(double width, double height) {
              tester.view.physicalSize = Size(width, height);
              tester.view.devicePixelRatio = 1;
              addTearDown(tester.view.reset);
            }

            // Where the sheet and the introduction are measured.
            void phone() =>
                large ? useSmallScreen(tester, textScale: 2) : size(412, 892);

            Future<void> check() async {
              expect(tester.takeException(), isNull);
              if (large) return;
              await expectLater(tester, meetsGuideline(textContrastGuideline));
              await expectLater(
                tester,
                meetsGuideline(androidTapTargetGuideline),
              );
              await expectLater(
                tester,
                meetsGuideline(labeledTapTargetGuideline),
              );
            }

            final semantics = tester.ensureSemantics();
            phone();
            await TestApp(ask: true, settings: settings).pump(tester);
            expect(_sheet, findsOneWidget);
            await check();
            await _tap(tester, find.text(l10n.notNow));
            // The notice is under the card of the wird, below a small screen.
            await tester.scrollUntilVisible(
              find.text(l10n.blockedNotice),
              200,
              scrollable: find.byType(Scrollable).hitTestable().first,
            );
            expect(find.text(l10n.blockedNotice), findsOneWidget);
            await check();

            for (final route in [AppRoutes.reminders, AppRoutes.prayerTimes]) {
              // Tall enough for everything when measuring: rows that are half
              // scrolled away would spoil the contrast.
              if (!large) size(600, 6000);
              final app = TestApp(settings: settings);
              await app.kill(tester);
              await app.pump(tester);
              await _go(tester, route);
              await check();
              if (large) {
                final list = find.byType(Scrollable).hitTestable().first;
                final position = tester.state<ScrollableState>(list).position;
                while (position.pixels < position.maxScrollExtent) {
                  position.jumpTo(position.pixels + 300);
                  await tester.pumpAndSettle();
                  await check();
                }
              }
            }

            // The reminders step of the introduction.
            phone();
            final app = TestApp(
              settings: AppSettings(language: language, themeMode: theme),
            );
            await app.kill(tester);
            await app.pump(tester);
            await _tap(tester, find.text(l10n.next));
            await check();
            semantics.dispose();
          });
        }
      }
    }
  });
}
