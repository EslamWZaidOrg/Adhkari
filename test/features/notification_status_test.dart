import 'package:adhkari/app/router.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/reminders/notification_target.dart';
import 'package:adhkari/features/reminders/reminder_kinds.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app.dart';

final _l10n = lookupAppLocalizations(const Locale('ar'));

void _size(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<void> _openCenter(WidgetTester tester) async {
  ProviderScope.containerOf(tester.element(find.byType(Navigator).first))
      .read(routerProvider)
      .push(AppRoutes.reminders)
      .ignore();
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

AppSettings _many() => withPreset(
  AppSettings(onboarded: true, prayer: cairo),
  ReminderPreset.many,
  devContent,
);

void main() {
  setUpAll(loadAppFonts);

  testWidgets('says what the phone allows, what comes, and tries it', (
    tester,
  ) async {
    _size(tester, const Size(412, 6000));
    final app = TestApp(settings: _many())
      ..reminders.allowed = true
      ..reminders.exact = false;
    app.platform.batteryUnrestricted = false;
    await app.pump(tester);
    await _openCenter(tester);
    expect(find.text(_l10n.troubleStatusOn), findsOneWidget);
    expect(find.text(_l10n.onTimeTitle), findsOneWidget);
    expect(find.text(_l10n.notifBatteryOff), findsOneWidget);
    expect(find.text(_l10n.notifBatteryFix), findsOneWidget);
    expect(find.text(_l10n.notifNextTitle), findsOneWidget);
    expect(find.text(_l10n.notifNextNone), findsNothing);
    await _tap(tester, find.text(_l10n.sendTest));
    await _tap(tester, find.text(_l10n.notifTestLater));
    expect((app.reminders.tests, app.reminders.laterTests), (1, 1));
  });

  testWidgets('a phone that allows everything has nothing to fix', (
    tester,
  ) async {
    _size(tester, const Size(412, 6000));
    final app = TestApp(settings: _many())..reminders.allowed = true;
    await app.pump(tester);
    await _openCenter(tester);
    expect(find.text(_l10n.notifExactOn), findsOneWidget);
    expect(find.text(_l10n.notifBatteryOk), findsOneWidget);
    expect(find.text(_l10n.notifExactFix), findsNothing);
    expect(find.text(_l10n.notifBatteryFix), findsNothing);
  });

  testWidgets('few, some or many, and your own after a change', (tester) async {
    _size(tester, const Size(412, 6000));
    final app = TestApp(settings: _many())..reminders.allowed = true;
    await app.pump(tester);
    await _openCenter(tester);
    bool chosen(String label) => tester
        .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, label))
        .selected;
    expect(chosen(_l10n.notifMany), isTrue);
    expect(find.text(_l10n.notifCustom), findsNothing);

    await _tap(tester, find.widgetWithText(ChoiceChip, _l10n.notifFew));
    var stored = await AppSettings.load(app.db);
    expect(presetOf(stored, devContent), ReminderPreset.few);
    expect(stored.nudges.enabled, isFalse);

    await _tap(tester, find.widgetWithText(SwitchListTile, _l10n.nudgesSwitch));
    expect(find.text(_l10n.notifCustom), findsOneWidget);
    stored = await AppSettings.load(app.db);
    expect(presetOf(stored, devContent), isNull);
  });

  testWidgets('the alerts before and at the prayer switch apart', (
    tester,
  ) async {
    _size(tester, const Size(412, 6000));
    final app = TestApp(settings: _many())..reminders.allowed = true;
    await app.pump(tester);
    await _openCenter(tester);
    await _tap(tester, find.text(_l10n.showDetails).first);
    await _tap(
      tester,
      find.widgetWithText(SwitchListTile, _l10n.notifBeforeSwitch),
    );
    var stored = await AppSettings.load(app.db);
    expect(
      (stored.prayerAlerts.earlyOn, stored.prayerAlerts.atTimeOn),
      (false, true),
    );
    await _tap(
      tester,
      find.widgetWithText(SwitchListTile, _l10n.notifAtSwitch),
    );
    stored = await AppSettings.load(app.db);
    expect(stored.prayerAlerts.enabled, isFalse);
  });

  testWidgets('the new notifications open their screens', (tester) async {
    for (final (payload, target) in [
      (NotificationTarget.myWirdPayload, isA<MyWirdTarget>()),
      (NotificationTarget.memorizePayload, isA<MemorizeTarget>()),
    ]) {
      final parsed = NotificationTarget.parse(payload)!;
      expect(parsed, target);
      final app = TestApp(launch: parsed);
      await app.kill(tester);
      await app.pump(tester);
      expect(find.byType(BackButton), findsOneWidget);
    }
  });

  for (final language in AppLanguage.values) {
    for (final (theme, senior) in [
      (ThemeMode.light, false),
      (ThemeMode.dark, true),
    ]) {
      testWidgets('fits a small phone, ${language.code} ${theme.name}', (
        tester,
      ) async {
        useSmallScreen(tester, textScale: 2);
        final app =
            TestApp(
                settings: _many().copyWith(
                  language: language,
                  themeMode: theme,
                  seniorMode: senior,
                ),
              )
              ..reminders.allowed = true
              ..reminders.exact = false;
        app.platform.batteryUnrestricted = false;
        await app.pump(tester);
        for (final route in [AppRoutes.reminders, AppRoutes.reminderHelp]) {
          ProviderScope.containerOf(
            tester.element(find.byType(Navigator).first),
          ).read(routerProvider).push(route).ignore();
          await tester.pumpAndSettle();
          for (var i = 0; i < 40; i++) {
            expect(tester.takeException(), isNull);
            await tester.drag(
              find.byType(ListView).last,
              const Offset(0, -300),
            );
            await tester.pumpAndSettle();
          }
        }
      });
    }
  }
}
