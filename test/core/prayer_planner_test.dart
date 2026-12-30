import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/prayer_times.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/reminders/notification_plan.dart';
import 'package:adhkari/features/reminders/notification_target.dart';
import 'package:adhkari/features/reminders/reminder_kinds.dart';
import 'package:adhkari/features/reminders/nudge_planner.dart';
import 'package:adhkari/features/reminders/prayer_planner.dart';
import 'package:adhkari/features/reminders/reminder_planner.dart';
import 'package:adhkari/features/reminders/reminder_rules.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';

/// Only the alerts at the time of each prayer.
const _on = PrayerAlerts(enabled: true, early: false);

AppSettings _with(PrayerAlerts alerts, {PrayerSettings? city}) =>
    AppSettings(onboarded: true, prayer: city ?? cairo, prayerAlerts: alerts);

void main() {
  final now = DateTime(2026, 3, 10, 0, 1);

  group('prayer planner', () {
    test('the five prayers for 14 days, never sunrise', () {
      final plan = planPrayers(now: now, settings: _with(_on));
      expect(plan.length, 5 * prayerDays);
      expect(plan.map((p) => p.prayer).toSet(), PrayerAlerts.allPrayers);
      expect(dayKey(plan.last.time), '2026-03-23');
      for (final alert in plan) {
        expect(alert.at, alert.time);
        expect(alert.at.isAfter(now), isTrue);
      }
    });

    test('ids are unique, stable and apart from every other notification', () {
      for (var day = 0; day < 60; day++) {
        final at = DateTime(2026, 1, 1 + day, 0, 1);
        final ids = [
          for (final p in planPrayers(now: at, settings: _with(_on))) p.id,
        ];
        expect(ids.toSet().length, ids.length);
        expect(ids.every(isPrayerId), isTrue);
        expect(ids.any(isNudgeId), isFalse);
      }
      final others = {
        for (final kind in WirdKind.timed) ...reminderIds(kind),
        for (final kind in WirdKind.values) snoozeId(kind),
        990,
      };
      expect(others.any(isPrayerId), isFalse);
      int idOf(DateTime at) => planPrayers(now: at, settings: _with(_on))
          .firstWhere(
            (p) =>
                p.prayer == PrayerTime.isha && dayKey(p.time) == '2026-03-15',
          )
          .id;
      expect(idOf(now), idOf(now.add(const Duration(days: 3))));
    });

    test('one prayer off, and minutes before', () {
      final plan = planPrayers(
        now: now,
        settings: _with(
          const PrayerAlerts(
            enabled: true,
            prayers: {PrayerTime.fajr, PrayerTime.maghrib},
            before: 10,
            atTime: false,
          ),
        ),
      );
      expect(plan.length, 2 * prayerDays);
      for (final alert in plan) {
        expect(alert.time.difference(alert.at), const Duration(minutes: 10));
        expect(alert.time, cairo.timesOn(alert.time)[alert.prayer]);
      }
    });

    test('nothing when muted, off or without a city', () {
      expect(
        planPrayers(now: now, settings: _with(_on).copyWith(muted: true)),
        isEmpty,
      );
      expect(
        planPrayers(now: now, settings: _with(const PrayerAlerts())),
        isEmpty,
      );
      expect(
        planPrayers(
          now: now,
          settings: const AppSettings(prayerAlerts: _on),
        ),
        isEmpty,
      );
    });

    // Run with TZ=Africa/Cairo too, where the clock changes on 24 April 2026.
    test('follows the prayer across the clock change', () {
      final from = DateTime(2026, 4, 18);
      final dhuhr = [
        for (final p in planPrayers(now: from, settings: _with(_on)))
          if (p.prayer == PrayerTime.dhuhr) p.at,
      ];
      expect(dhuhr.length, prayerDays);
      for (var i = 1; i < dhuhr.length; i++) {
        final apart = dhuhr[i].difference(dhuhr[i - 1]).inMinutes;
        expect(apart, inInclusiveRange(24 * 60 - 2, 24 * 60 + 2));
      }
      for (final at in dhuhr) {
        expect(at, cairo.timesOn(at)[PrayerTime.dhuhr]);
      }
    });

    test('an isha after midnight is not lost', () {
      // Far to the west of the phone's zone, isha falls on the next day.
      const west = PrayerSettings(
        city: City(
          name: 'West',
          nameAr: 'West',
          country: '',
          latitude: 20,
          longitude: -90,
        ),
        method: PrayerMethod.egyptian,
      );
      final yesterday = west.timesOn(DateTime(2026, 3, 9))[PrayerTime.isha]!;
      expect(dayKey(yesterday), '2026-03-10');
      final plan = planPrayers(
        now: yesterday.subtract(const Duration(minutes: 5)),
        settings: _with(_on, city: west),
      );
      expect(plan.first.prayer, PrayerTime.isha);
      expect(plan.first.at, yesterday);
      expect(plan.map((p) => p.id).toSet().length, plan.length);
    });

    test('an alert that is due is not cancelled for an hour', () {
      final fajr = cairo.timesOn(now)[PrayerTime.fajr]!;
      // The one at the time of the prayer.
      final id = planPrayers(
        now: now,
        settings: _with(_on),
      ).firstWhere((p) => !p.early).id;
      Set<int> late(Duration after) => lateIds(
        planAll(
          now: fajr.add(after),
          settings: _with(_on),
          content: devContent,
          facts: const ReminderFacts(),
        ),
        fajr.add(after),
      );
      expect(late(const Duration(minutes: 20)), contains(id));
      expect(late(const Duration(hours: 2)), isNot(contains(id)));
    });
  });

  group('other notifications keep away', () {
    test('a wird reminder follows a prayer alert that it would meet', () {
      final asr = cairo.timesOn(now)[PrayerTime.asr]!;
      final settings = _with(_on).copyWith(
        reminders: {
          ...AppSettings.defaultReminders,
          WirdKind.evening: ReminderSetting(
            enabled: true,
            minute: asr.hour * 60 + asr.minute,
          ),
        },
      );
      final first = planReminders(
        now: now,
        settings: settings,
        completedToday: const {},
        content: devContent,
      ).first;
      expect(first.at, asr.add(prayerSpacing));
    });

    test('dhikr notifications stay 10 minutes away', () {
      final settings = _with(const PrayerAlerts(enabled: true, before: 15))
          .copyWith(nudges: const NudgeSettings(enabled: true, perDay: 5));
      final alerts = planPrayers(now: now, settings: settings);
      final nudges = planNudges(
        now: now,
        settings: settings,
        content: devContent,
        seed: 1,
      );
      expect(nudges, isNotEmpty);
      for (final nudge in nudges) {
        for (final alert in alerts) {
          expect(
            nudge.at.difference(alert.at).abs(),
            greaterThanOrEqualTo(prayerSpacing),
          );
        }
      }
    });
  });

  group('settings', () {
    test('round trip', () {
      final settings = _with(
        const PrayerAlerts(
          enabled: true,
          prayers: {PrayerTime.isha},
          before: 20,
        ),
      ).copyWith(offerSeen: AppSettings.offerVersion, blockedNoticeDone: true);
      final read = AppSettings.fromJson(settings.toJson());
      expect(read.toJson(), settings.toJson());
      expect(read.prayerAlerts.prayers, {PrayerTime.isha});
      expect(
        (read.offerSeen, read.blockedNoticeDone),
        (AppSettings.offerVersion, true),
      );
    });

    test('damaged values fall back and sunrise is never taken', () {
      expect(PrayerAlerts.fromJson('x').enabled, isFalse);
      final read = PrayerAlerts.fromJson({
        'enabled': 'yes',
        'prayers': ['sunrise', 'asr', 'noon'],
        'before': 7,
      });
      expect((read.enabled, read.before), (false, PrayerAlerts.defaultBefore));
      expect(read.prayers, {PrayerTime.asr});
      expect(
        PrayerAlerts.fromJson({'prayers': 3}).prayers,
        PrayerAlerts.allPrayers,
      );
    });

    test('the bells turn on alone and the last one turns all off', () {
      final one = const PrayerAlerts().withPrayer(PrayerTime.asr, true);
      expect(one.enabled, isTrue);
      expect(one.prayers, {PrayerTime.asr});
      final none = one.withPrayer(PrayerTime.asr, false);
      expect(none.enabled, isFalse);
      expect(none.prayers, PrayerAlerts.allPrayers);
    });

    test('clearing the city stops the alerts', () {
      expect(_with(_on).withoutCity().prayerAlerts.enabled, isFalse);
    });
  });

  group('when to speak up', () {
    bool offer(AppSettings settings, {bool allowed = false}) =>
        shouldOfferReminders(
          settings: settings,
          content: devContent,
          allowed: allowed,
        );
    const fresh = AppSettings(onboarded: true);
    const chosen = AppSettings(
      onboarded: true,
      nudges: NudgeSettings(enabled: true),
    );

    test('the offer', () {
      expect(offer(fresh), isTrue);
      expect(offer(fresh, allowed: true), isTrue);
      expect(offer(chosen), isTrue);
      // One kind alone is not most of them.
      expect(offer(chosen, allowed: true), isTrue);
      final all = withPreset(fresh, ReminderPreset.many, devContent);
      expect(offer(all, allowed: true), isFalse);
      expect(offer(all), isTrue);
      expect(offer(fresh.copyWith(muted: true)), isFalse);
      expect(
        offer(fresh.copyWith(offerSeen: AppSettings.offerVersion)),
        isFalse,
      );
      expect(offer(const AppSettings()), isFalse);
    });

    test('the notice needs a chosen reminder', () {
      bool notice(AppSettings settings, {bool allowed = false}) =>
          shouldShowBlockedNotice(
            settings: settings,
            content: devContent,
            allowed: allowed,
          );
      expect(notice(fresh), isFalse);
      expect(notice(chosen), isTrue);
      expect(notice(chosen, allowed: true), isFalse);
      expect(notice(chosen.copyWith(muted: true)), isFalse);
      expect(notice(chosen.copyWith(blockedNoticeDone: true)), isFalse);
    });

    test('who had the first offer sees the new one once', () {
      expect(offer(fresh.copyWith(offerSeen: 1)), isTrue);
    });

    test('the offer starts with everything on', () {
      expect(const ReminderChoice().kinds, {...ReminderKind.values});
    });
  });

  test('a tap before the app is ready waits for it', () {
    final inbox = TargetInbox()..add(const PrayerTarget());
    final opened = <NotificationTarget>[];
    expect(inbox.attach(opened.add), isA<PrayerTarget>());
    expect(opened, isEmpty);
    inbox.add(const HomeTarget());
    expect(opened.single, isA<HomeTarget>());
  });

  test('payloads', () {
    expect(NotificationTarget.parse('prayer'), isA<PrayerTarget>());
    expect(NotificationTarget.parse('prayers'), isA<HomeTarget>());
    expect(NotificationTarget.parse('x:y'), isA<HomeTarget>());
  });
}
