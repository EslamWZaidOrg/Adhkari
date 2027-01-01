import 'package:adhkari/app/router.dart';
import 'package:adhkari/core/audio.dart';
import 'package:adhkari/core/prayer_times.dart';
import 'package:adhkari/core/settings.dart';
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
  final played = <MethodCall>[];
  final adhan = PrayerSound.recordings.first;

  setUpAll(loadAppFonts);
  setUp(() {
    played.clear();
    messenger.setMockMethodCallHandler(audio, (call) async {
      played.add(call);
      return call.method == 'play' ? true : null;
    });
  });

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
      expect(played.single.method, 'play');
      expect((played.single.arguments as Map)['value'], adhan.file);

      await tester.tap(find.byTooltip(l10n.adhanStopListening(name)));
      await tester.pumpAndSettle();
      expect(played.last.method, 'stop');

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
    router.pop();
    await tester.pumpAndSettle();
    expect(played.last.method, 'stop');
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

    test(
      'plays an adhan itself and leaves the rest to notifications',
      () async {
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
        // Fourteen dhuhrs with the adhan; at the time of the other four, and
        // before all five, a notification.
        expect(adhans, hasLength(14));
        expect(scheduled, hasLength(14 * 9));
      },
    );
  });
}
