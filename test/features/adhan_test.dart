import 'package:adhkari/app/router.dart';
import 'package:adhkari/core/audio.dart';
import 'package:adhkari/core/prayer_times.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/reminders/prayer_planner.dart';
import 'package:adhkari/features/reminders/notification_target.dart';
import 'package:adhkari/features/reminders/reminder_service.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const audio = MethodChannel('adhkari/audio');
  const phone = MethodChannel('adhkari/adhan');
  final played = <MethodCall>[];
  final asked = <MethodCall>[];
  var alarmVolume = 5;
  var silent = false;
  final adhan = PrayerSound.recordings.first;

  setUpAll(loadAppFonts);
  setUp(() {
    played.clear();
    messenger.setMockMethodCallHandler(audio, (call) async {
      played.add(call);
      return call.method == 'play' ? true : null;
    });
    asked.clear();
    alarmVolume = 5;
    silent = false;
    messenger.setMockMethodCallHandler(phone, (call) async {
      asked.add(call);
      return switch (call.method) {
        'preview' || 'test' => true,
        'state' => {
          'alarmVolume': alarmVolume,
          'silent': silent,
          'blocked': false,
        },
        _ => null,
      };
    });
  });

  Iterable<MethodCall> calls(String method) =>
      asked.where((call) => call.method == method);

  Future<ProviderContainer> open(WidgetTester tester, TestApp app) async {
    await app.pump(tester);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(NavigationBar)),
    );
    container.read(routerProvider).push(AppRoutes.adhan).ignore();
    await tester.pumpAndSettle();
    return container;
  }

  for (final language in AppLanguage.values) {
    testWidgets('choose and listen, ${language.code}, large text', (
      tester,
    ) async {
      useSmallScreen(tester, textScale: 2);
      final l10n = lookupAppLocalizations(language.locale);
      final app = TestApp(
        settings: AppSettings(
          onboarded: true,
          language: language,
          prayer: cairo,
        ),
      )..reminders.allowed = true;
      final container = await open(tester, app);
      AppSettings now() => container.read(settingsProvider);
      final list = find.byType(Scrollable).first;

      final dhuhr = find.textContaining(l10n.prayerDhuhr);
      await tester.scrollUntilVisible(dhuhr, 100, scrollable: list);
      await tester.ensureVisible(dhuhr);
      await tester.pumpAndSettle();
      await tester.tap(dhuhr);
      await tester.pumpAndSettle();
      // One recording: nothing to pick between.
      final full = find.widgetWithText(ListTile, l10n.adhanFull);
      await tester.ensureVisible(full);
      await tester.pumpAndSettle();
      await tester.tap(full);
      await tester.pumpAndSettle();
      expect(now().prayerAlerts.heardAt(PrayerTime.dhuhr), adhan);
      expect(now().prayerAlerts.heardAt(PrayerTime.fajr), PrayerSound.none);

      final name = language == AppLanguage.arabic
          ? adhan.arabic
          : adhan.english;
      final play = find.byTooltip(l10n.adhanListen(name));
      await tester.scrollUntilVisible(play, 150, scrollable: list);
      await tester.ensureVisible(play);
      await tester.pumpAndSettle();
      await tester.tap(play);
      await tester.pumpAndSettle();
      // The same way as at the time of a prayer, not the player of the app.
      expect(played, isEmpty);
      expect(calls('preview').single.arguments, {
        'sound': adhan.file,
        'volume': 1.0,
        'alarm': true,
      });

      await tester.tap(find.byTooltip(l10n.adhanStopListening(name)));
      await tester.pumpAndSettle();
      expect(asked.any((call) => call.method == 'stopPreview'), isTrue);
      expect(find.byTooltip(l10n.adhanListen(name)), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text(l10n.adhanNoteAndroid),
        200,
        scrollable: list,
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('leaving stops a preview but not a recitation', (tester) async {
    final l10n = lookupAppLocalizations(const Locale('ar'));
    final app = TestApp(settings: AppSettings(onboarded: true, prayer: cairo));
    final container = await open(tester, app);
    final router = container.read(routerProvider);

    await container
        .read(audioProvider)
        .play(AudioSource.url('https://example.org/112.mp3'));
    router.pop();
    await tester.pumpAndSettle();
    expect(played.map((c) => c.method), ['play']);

    router.push(AppRoutes.adhan).ignore();
    await tester.pumpAndSettle();
    final play = find.byTooltip(l10n.adhanListen(adhan.arabic));
    await tester.scrollUntilVisible(
      play,
      150,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(play);
    await tester.pumpAndSettle();
    await tester.tap(play);
    await tester.pumpAndSettle();
    asked.clear();
    router.pop();
    await tester.pumpAndSettle();
    expect(calls('stopPreview'), hasLength(1));
    expect(played.map((c) => c.method), ['play']);
  });

  testWidgets('one switch does all the adhan needs', (tester) async {
    final l10n = lookupAppLocalizations(const Locale('ar'));
    final app = TestApp(settings: AppSettings(onboarded: true, prayer: cairo))
      ..reminders.exact = false;
    app.platform.batteryUnrestricted = false;
    final container = await open(tester, app);
    PrayerAlerts now() => container.read(settingsProvider).prayerAlerts;
    expect(now().adhanOn, isFalse);

    await tester.tap(find.text(l10n.adhanSwitch));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.allow));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.notNow));
    await tester.pumpAndSettle();
    for (final prayer in PrayerAlerts.allPrayers) {
      expect(now().heardAt(prayer), adhan);
    }
    expect(now().overSilent, isTrue);

    // What is still missing, each with its button.
    expect(find.text(l10n.adhanNoExact), findsOneWidget);
    expect(find.text(l10n.adhanStatusOk), findsNothing);
    await tester.tap(find.text(l10n.adhanFixExact));
    await tester.pumpAndSettle();
    expect(app.reminders.exactRequests, 1);
    expect(find.text(l10n.adhanNoExact), findsNothing);
    expect(find.text(l10n.adhanStatusOk), findsOneWidget);
    // Battery saving is advice and no warning.
    expect(
      find.textContaining(l10n.adhanNext('', '').split(':').first),
      findsOne,
    );

    await tester.tap(find.text(l10n.adhanTest));
    await tester.pumpAndSettle();
    expect((calls('test').single.arguments as Map)['alarm'], isTrue);
    expect(find.text(l10n.adhanTestSoon), findsOneWidget);

    await tester.tap(find.text(l10n.adhanOverSilent));
    await tester.pumpAndSettle();
    expect(now().overSilent, isFalse);

    await tester.tap(find.text(l10n.adhanSwitch));
    await tester.pumpAndSettle();
    expect(now().adhanOn, isFalse);
    expect(now().heardAt(PrayerTime.fajr), PrayerSound.tone);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a silent phone is said once the adhan keeps to it', (
    tester,
  ) async {
    silent = true;
    final l10n = lookupAppLocalizations(const Locale('ar'));
    final app = TestApp(
      settings: AppSettings(
        onboarded: true,
        prayer: cairo,
        prayerAlerts: const PrayerAlerts().withAdhan(true),
      ),
    )..reminders.allowed = true;
    await open(tester, app);
    expect(find.text(l10n.adhanSilentNow), findsNothing);
    await tester.tap(find.text(l10n.adhanOverSilent));
    await tester.pumpAndSettle();
    expect(find.text(l10n.adhanSilentNow), findsOneWidget);
    await tester.tap(find.text(l10n.adhanLetOverSilent));
    await tester.pumpAndSettle();
    expect(find.text(l10n.adhanSilentNow), findsNothing);
  });

  testWidgets('the adhan without a city asks for one', (tester) async {
    final l10n = lookupAppLocalizations(const Locale('ar'));
    final app = TestApp(
      settings: AppSettings(
        onboarded: true,
        prayerAlerts: const PrayerAlerts().withAdhan(true),
      ),
    )..reminders.allowed = true;
    await open(tester, app);
    expect(find.text(l10n.adhanNoCity), findsOneWidget);
    expect(find.text(l10n.adhanStatusOk), findsNothing);
    await tester.scrollUntilVisible(
      find.text(l10n.adhanTrouble),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('an alarm volume of zero is said and put right', (tester) async {
    alarmVolume = 0;
    final l10n = lookupAppLocalizations(const Locale('ar'));
    final app = TestApp(
      settings: AppSettings(
        onboarded: true,
        prayer: cairo,
        prayerAlerts: const PrayerAlerts().withAdhan(true),
      ),
    )..reminders.allowed = true;
    await open(tester, app);
    expect(find.text(l10n.adhanVolumeZero), findsOneWidget);
    alarmVolume = 5;
    await tester.tap(find.text(l10n.adhanRaiseVolume));
    await tester.pumpAndSettle();
    expect(calls('raiseVolume'), hasLength(1));
    expect(find.text(l10n.adhanStatusOk), findsOneWidget);
  });

  testWidgets('a tapped iPhone notification plays it all, and stops', (
    tester,
  ) async {
    useSmallScreen(tester, textScale: 2);
    final l10n = lookupAppLocalizations(const Locale('ar'));
    final app = TestApp(
      settings: AppSettings(onboarded: true, prayer: cairo),
      launch: PrayerTarget(adhan: adhan),
    );
    await app.pump(tester);
    expect(find.text(l10n.adhanPlaying), findsOneWidget);
    expect(played.single.method, 'play');
    expect(tester.takeException(), isNull);

    await tester.tap(find.text(l10n.adhanStop));
    await tester.pumpAndSettle();
    expect(find.text(l10n.adhanPlaying), findsNothing);
    expect(played.last.method, 'stop');
  });

  group('the service', () {
    const plugin = MethodChannel('dexterous.com/flutter/local_notifications');
    final scheduled = <Map<Object?, Object?>>[];
    final adhans = <Object?>[];

    setUp(() {
      AndroidFlutterLocalNotificationsPlugin.registerWith();
      scheduled.clear();
      adhans.clear();
      messenger.setMockMethodCallHandler(plugin, (call) async {
        if (call.method == 'zonedSchedule') {
          scheduled.add(call.arguments as Map);
        }
        return call.method == 'pendingNotificationRequests' ? <Object>[] : null;
      });
      messenger.setMockMethodCallHandler(const MethodChannel('adhkari/adhan'), (
        call,
      ) async {
        adhans.addAll(call.arguments as List);
        return null;
      });
    });

    test('plays an adhan itself and leaves the rest to notifications', () async {
      final db = memoryDatabase();
      addTearDown(db.close);
      final today = DateTime.now();
      await ReminderService().sync(
        db: db,
        settings: AppSettings(
          prayer: cairo,
          message: const AppMessage(enabled: false),
          libraryNews: false,
          prayerAlerts: const PrayerAlerts(enabled: true)
              .withSound(PrayerTime.dhuhr, adhan),
        ),
        content: devContent,
        now: DateTime(today.year, today.month, today.day + 1, 0, 1),
      );
      // Five weeks of dhuhrs with the adhan; at the time of the other four, and
      // before all five, a notification.
      expect(adhans, hasLength(nativePrayerDays));
      expect(scheduled, hasLength(14 * 9));
    });
  });
}
