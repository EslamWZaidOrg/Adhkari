import 'package:adhkari/app/router.dart';
import 'package:adhkari/core/prayer_times.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/reminders/voice/voice_plan.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app.dart';

final _l10n = lookupAppLocalizations(const Locale('ar'));

Future<void> _open(WidgetTester tester, String route) async {
  ProviderScope.containerOf(tester.element(find.byType(Navigator).first))
      .read(routerProvider)
      .push(route)
      .ignore();
  await tester.pumpAndSettle();
}

Future<void> _show(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(
    finder,
    200,
    scrollable: find.byType(Scrollable).last,
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadAppFonts);

  const channel = MethodChannel('adhkari/voice');
  final calls = <MethodCall>[];

  void phone(WidgetTester tester, {required bool arabic}) {
    calls.clear();
    final messenger = tester.binding.defaultBinaryMessenger
      ..setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        return switch (call.method) {
          'state' => {'arabic': arabic},
          'preview' => true,
          _ => null,
        };
      });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
  }

  testWidgets('a phrase is listened to, unticked and a pace chosen', (
    tester,
  ) async {
    phone(tester, arabic: true);
    tester.view.physicalSize = const Size(360, 3600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final app = TestApp();
    await app.pump(tester);
    await _open(tester, AppRoutes.voiceDhikr);
    expect(find.text(_l10n.voiceSoundPhone), findsOneWidget);
    final first = voicePhrases(devContent).first;
    final listen = find.byTooltip(_l10n.voiceListen(first.text));
    await _show(tester, listen);
    await tester.tap(listen);
    await tester.pumpAndSettle();
    final preview = calls.lastWhere((c) => c.method == 'preview');
    expect((preview.arguments as Map)['key'], voiceKey(first.id));
    expect(find.byTooltip(_l10n.voiceStop), findsOneWidget);

    await tester.tap(find.text(first.text));
    await tester.pumpAndSettle();
    await tester.tap(
      find.widgetWithText(ChoiceChip, _l10n.voiceMinutes(15, '١٥')),
    );
    await tester.pumpAndSettle();
    final stored = (await AppSettings.load(app.db)).voice;
    expect(stored.off, {first.id});
    expect(stored.every, 15);
    expect(stored.enabled, isFalse);
  });

  testWidgets('without an Arabic voice it says so and how to add one', (
    tester,
  ) async {
    phone(tester, arabic: false);
    await TestApp().pump(tester);
    await _open(tester, AppRoutes.voiceDhikr);
    expect(find.text(_l10n.voiceNoArabic), findsOneWidget);
    await tester.tap(find.text(_l10n.voiceInstall));
    await tester.pumpAndSettle();
    expect(calls.any((c) => c.method == 'install'), isTrue);
  });

  testWidgets('the dhikr of the day stand under one heading, off at first', (
    tester,
  ) async {
    phone(tester, arabic: true);
    tester.view.physicalSize = const Size(360, 3600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await TestApp().pump(tester);
    await _open(tester, AppRoutes.reminders);
    await _show(tester, find.text(_l10n.voiceGroup));
    final row = find.widgetWithText(SwitchListTile, _l10n.voiceTitle);
    await _show(tester, row);
    expect(tester.widget<SwitchListTile>(row).value, isFalse);
    await _show(tester, find.text(_l10n.nudgesSwitch));
    await _show(tester, find.text(_l10n.popupSwitch));
    expect(find.text(_l10n.popupSwitch), findsOneWidget);
  });

  testWidgets('the words of the time are a choice beside the adhan', (
    tester,
  ) async {
    phone(tester, arabic: true);
    tester.view.physicalSize = const Size(360, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final app = TestApp(
      settings: AppSettings(
        onboarded: true,
        prayer: cairo,
        prayerAlerts: const PrayerAlerts(enabled: true),
      ),
    );
    await app.pump(tester);
    await _open(tester, AppRoutes.adhan);
    final asr = find.textContaining(_l10n.prayerAsr);
    await _show(tester, asr);
    await tester.tap(asr);
    await tester.pumpAndSettle();
    await tester.tap(find.text(_l10n.voiceEarlySpoken));
    await tester.pumpAndSettle();
    // The permission for notifications comes first.
    await tester.tap(find.text(_l10n.allow).last);
    await tester.pumpAndSettle();
    // Then the offer of exact alarms, which is not needed here.
    if (find.byType(AlertDialog).evaluate().isNotEmpty) {
      await tester.tap(find.text(_l10n.notNow));
      await tester.pumpAndSettle();
    }
    var stored = (await AppSettings.load(app.db)).prayerAlerts;
    expect(stored.spokenEarly, {PrayerTime.asr});
    await tester.tap(asr);
    await tester.pumpAndSettle();
    await tester.tap(find.text(_l10n.voicePrayerSound).last);
    await tester.pumpAndSettle();
    if (find.byType(AlertDialog).evaluate().isNotEmpty) {
      await tester.tap(find.text(_l10n.notNow));
      await tester.pumpAndSettle();
    }
    stored = (await AppSettings.load(app.db)).prayerAlerts;
    expect(stored.soundOf(PrayerTime.asr), PrayerSound.voice);
  });
}
