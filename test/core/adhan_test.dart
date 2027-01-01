import 'dart:convert';

import 'package:adhkari/core/prayer_times.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/lock_card/lock_card.dart';
import 'package:adhkari/features/reminders/adhan_plan.dart';
import 'package:adhkari/features/reminders/notification_plan.dart';
import 'package:adhkari/features/reminders/notification_target.dart';
import 'package:adhkari/features/reminders/prayer_planner.dart';
import 'package:adhkari/features/session/session_controller.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show Locale;

import '../support/app.dart';

void main() {
  final adhan = PrayerSound.recordings.first;
  final now = DateTime(2026, 3, 10, 1);
  const dhuhr = PrayerTime.dhuhr;

  AppSettings settings(PrayerAlerts alerts) =>
      AppSettings(prayer: cairo, prayerAlerts: alerts);

  group('settings', () {
    test('from before the adhan every prayer keeps the short tone', () {
      final alerts = PrayerAlerts.fromJson({
        'enabled': true,
        'prayers': ['fajr', 'dhuhr'],
        'before': 10,
        'early': true,
        'atTime': true,
      });
      for (final prayer in PrayerAlerts.allPrayers) {
        expect(alerts.soundOf(prayer), PrayerSound.tone);
      }
      expect(alerts.heardAt(PrayerTime.fajr), PrayerSound.tone);
      expect(alerts.heardAt(PrayerTime.asr), PrayerSound.none);
      expect(alerts.volume, PrayerAlerts.maxVolume);
      expect(const AppSettings().lockCard, isFalse);
      expect(AppSettings.fromJson({}).lockCard, isFalse);
    });

    test('are kept, and what is not known falls back', () {
      final chosen = const PrayerAlerts()
          .withSound(dhuhr, adhan)
          .copyWith(volume: 50);
      final read = PrayerAlerts.fromJson(
        jsonDecode(jsonEncode(chosen.toJson())),
      );
      expect(read.heardAt(dhuhr), adhan);
      expect(read.volume, 50);
      final damaged = PrayerAlerts.fromJson({
        'sounds': {'dhuhr': 'gone', 'moon': 'tone'},
        'volume': 7,
      });
      expect(damaged.soundOf(dhuhr), PrayerSound.tone);
      expect(damaged.volume, PrayerAlerts.maxVolume);
    });

    test('an adhan for one prayer starts nothing else', () {
      final one = const PrayerAlerts().withSound(dhuhr, adhan);
      expect(one.prayers, {dhuhr});
      expect(one.earlyOn, isFalse);
      expect(one.heardAt(dhuhr), adhan);

      // Only the alerts before were on: the others stay silent at the time.
      final early = const PrayerAlerts(
        enabled: true,
        atTime: false,
      ).withSound(dhuhr, adhan);
      expect(early.earlyOn, isTrue);
      expect(early.heardAt(dhuhr), adhan);
      expect(early.heardAt(PrayerTime.asr), PrayerSound.none);
      expect(early.rings(PrayerTime.asr), isTrue);
    });

    test('one switch gives all five the adhan, and takes it back', () {
      final before = const PrayerAlerts(
        enabled: true,
        prayers: {dhuhr},
        early: false,
      );
      expect(before.adhanOn, isFalse);
      final on = before.withAdhan(true);
      expect(on.adhanOn, isTrue);
      expect(on.early, isFalse);
      for (final prayer in PrayerAlerts.allPrayers) {
        expect(on.heardAt(prayer), adhan);
      }
      final off = on.withAdhan(false);
      expect(off.adhanOn, isFalse);
      expect(off.heardAt(PrayerTime.fajr), PrayerSound.tone);
    });

    test('the adhan passes a silent phone unless that is switched off', () {
      expect(PrayerAlerts.fromJson({'enabled': true}).overSilent, isTrue);
      final off = const PrayerAlerts().copyWith(overSilent: false);
      expect(
        PrayerAlerts.fromJson(jsonDecode(jsonEncode(off.toJson()))).overSilent,
        isFalse,
      );
    });

    test('a bell or the switch turned on again is heard', () {
      final silent = const PrayerAlerts(
        enabled: true,
        early: false,
      ).withSound(dhuhr, PrayerSound.none);
      expect(silent.rings(dhuhr), isFalse);
      expect(silent.withPrayer(dhuhr, true).heardAt(dhuhr), PrayerSound.tone);
      final off = silent.withAlerts(atTime: false);
      expect(off.withAlerts(atTime: true).heardAt(dhuhr), PrayerSound.tone);
    });
  });

  group('planning', () {
    final alerts = const PrayerAlerts(enabled: true)
        .withSound(dhuhr, adhan)
        .withSound(PrayerTime.asr, PrayerSound.none);

    test('the sound is at the time only', () {
      final plan = planPrayers(now: now, settings: settings(alerts));
      final today = [
        for (final p in plan)
          if (p.time.day == now.day) p,
      ];
      expect(today.where((p) => p.sound == adhan).single.prayer, dhuhr);
      expect(today.singleWhere((p) => p.sound == adhan).early, isFalse);
      final asr = today.where((p) => p.prayer == PrayerTime.asr);
      expect(asr.single.early, isTrue);
    });

    test('the phone is told only about the adhans, and about a late one', () {
      final all = planAll(
        now: now,
        settings: settings(alerts),
        content: devContent,
        facts: const ReminderFacts(),
      );
      final time = cairo.timesOn(now)[dhuhr]!;
      final due = dueAdhans(all, time.add(const Duration(minutes: 5)));
      expect(due.first.at, time);
      expect(due.every(isAdhan), isTrue);
      expect(
        dueAdhans(all, time.add(const Duration(minutes: 11))).first.at,
        isNot(time),
      );

      final item = adhanItem(
        due.first,
        settings(alerts.copyWith(volume: 60)),
        lookupAppLocalizations(const Locale('ar')),
      );
      expect(item['at'], time.millisecondsSinceEpoch);
      expect(item['sound'], adhan.file);
      expect(item['volume'], 0.6);
      expect(item['alarm'], isTrue);
    });

    test('muted plans no adhan', () {
      final all = planAll(
        now: now,
        settings: settings(alerts).copyWith(muted: true),
        content: devContent,
        facts: const ReminderFacts(),
      );
      expect(dueAdhans(all, now), isEmpty);
    });

    test('a tap on an iPhone leads to the whole adhan', () {
      final target = NotificationTarget.parse(
        NotificationTarget.adhanPayload(adhan),
      );
      expect((target! as PrayerTarget).adhan, adhan);
      expect(
        (NotificationTarget.parse('adhan:gone')! as PrayerTarget).adhan,
        isNull,
      );
    });
  });

  group('the reminder of the khatma', () {
    const reminder = ReminderSetting(minute: 20 * 60, enabled: true);
    final chosen = settings(const PrayerAlerts())
        .copyWith(khatmaReminder: reminder);
    final today = chosen.dayKeyAt(DateTime(2026, 3, 10, 12));

    DateTime? next(DateTime now, {bool done = false}) =>
        nextKhatmaReminder(now, chosen, from: today, done: done);

    test('comes today until its time or its part is done', () {
      expect(next(DateTime(2026, 3, 10, 12)), DateTime(2026, 3, 10, 20));
      expect(
        next(DateTime(2026, 3, 10, 12), done: true),
        DateTime(2026, 3, 11, 20),
      );
      expect(next(DateTime(2026, 3, 10, 21)), DateTime(2026, 3, 11, 20));
    });
  });

  group('lock screen', () {
    final on = AppSettings(prayer: cairo, lockCard: true);
    List<LockCardState> states(
      AppSettings s, {
      Map<WirdKind, WirdProgress> today = const {},
    }) => lockCardStates(
      now: DateTime(2026, 3, 10, 8),
      settings: s,
      content: devContent,
      today: today,
    );

    test('is off until asked for, and with everything muted', () {
      expect(states(AppSettings(prayer: cairo)), isEmpty);
      expect(states(on.copyWith(muted: true)), isEmpty);
    });

    test('changes at each prayer and wird, without a gap', () {
      final all = states(on);
      expect(all.first.at, DateTime(2026, 3, 10, 8));
      expect(all.last.until, DateTime(2026, 3, 13, 8));
      for (var i = 1; i < all.length; i++) {
        expect(all[i].at, all[i - 1].until);
      }
      expect(all.first.link, 'adhkari://session/morning');
      expect(all.map((s) => s.link).toSet(), hasLength(3));
      final dhuhrTime = cairo.timesOn(DateTime(2026, 3, 10))[dhuhr]!;
      final before = all.lastWhere((s) => s.at.isBefore(dhuhrTime));
      expect(before.until, dhuhrTime);
    });

    test('counts only for today', () {
      final all = states(
        on,
        today: const {
          WirdKind.morning: WirdProgress(
            done: 2,
            total: 9,
            started: true,
            completed: false,
          ),
        },
      );
      final tomorrow = all.firstWhere(
        (s) => s.at.day == 11 && s.link.endsWith('morning'),
      );
      expect(all.first.text, isNot(tomorrow.text));
    });

    test('without a city the wird is the title', () {
      final all = states(const AppSettings(lockCard: true));
      expect(all.first.text, isEmpty);
      expect(all.first.title, isNotEmpty);
    });
  });
}
