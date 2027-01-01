import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/hijri.dart';
import 'package:adhkari/core/prayer_times.dart';
import 'package:adhkari/core/season.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/reminders/notification_plan.dart';
import 'package:adhkari/features/reminders/reminder_planner.dart';
import 'package:adhkari/features/reminders/season_planner.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';

DateTime _day(DateTime from, int days) =>
    DateTime(from.year, from.month, from.day + days);

/// The first day of Ramadan 1448 by the calendar of the app.
final DateTime _ramadan = () {
  var day = DateTime(2027, 1, 1);
  while (hijriDateOf(day).month != ramadanMonth) {
    day = _day(day, 1);
  }
  return day;
}();

AppSettings _wirds({int again = 30, int evening = 17 * 60}) => AppSettings(
  reminders: {
    for (final MapEntry(:key, :value) in AppSettings.defaultReminders.entries)
      key: value.copyWith(enabled: true, again: again),
    WirdKind.evening: ReminderSetting(
      minute: evening,
      enabled: true,
      again: again,
    ),
  },
);

List<Planned> _plan(
  AppSettings settings,
  DateTime now, {
  Set<WirdKind> completed = const {},
}) => upcoming(
  planAll(
    now: now,
    settings: settings,
    content: devContent,
    facts: ReminderFacts(completed: completed),
  ),
  now,
);

Iterable<(Planned, PlannedAgain)> _agains(List<Planned> plan) => [
  for (final p in plan)
    if (p.source case final PlannedAgain again) (p, again),
];

void main() {
  group('the second reminder', () {
    final now = DateTime(2027, 3, 20, 4, 30);

    test('is off until chosen', () {
      expect(_agains(_plan(_wirds(again: 0), now)), isEmpty);
      expect(const ReminderSetting(minute: 0).again, 0);
    });

    test('follows each wird by the chosen minutes, once', () {
      for (final minutes in ReminderSetting.againChoices) {
        final plan = _plan(_wirds(again: minutes), now);
        final firsts = {
          for (final p in plan)
            if (p.source case final PlannedReminder r)
              (r.kind, dayKey(r.at)): r.at,
        };
        final agains = _agains(plan).toList();
        expect(agains.length, firsts.length);
        for (final (item, again) in agains) {
          final first = again.at.subtract(Duration(minutes: minutes));
          expect(firsts[(again.kind, dayKey(first))], first);
          expect(item.at.difference(again.at).abs().inMinutes, lessThan(30));
          expect(item.id, inInclusiveRange(2000, 2059));
          expect(isPlannedId(item.id), isTrue);
          expect(againIds(again.kind), contains(item.id));
        }
        expect({for (final p in plan) p.id}.length, plan.length);
      }
    });

    test('goes as soon as its wird is finished, today only', () {
      final plan = _plan(_wirds(), now, completed: {WirdKind.morning});
      final mornings = [
        for (final (_, a) in _agains(plan))
          if (a.kind == WirdKind.morning) dayKey(a.at),
      ];
      expect(mornings, isNot(contains(dayKey(now))));
      expect(mornings, contains(dayKey(_day(now, 1))));
      expect(
        _agains(plan).where(
          (a) =>
              a.$2.kind == WirdKind.evening && dayKey(a.$2.at) == dayKey(now),
        ),
        hasLength(1),
      );
    });

    test('past midnight it still belongs to the day of the first one', () {
      final settings = _wirds(evening: 23 * 60 + 50);
      final after = DateTime(2027, 3, 21, 0, 5);
      bool tonight(Planned p) => p.at.isBefore(DateTime(2027, 3, 21, 1));
      List<Planned> of(Set<WirdKind> done) => [
        for (final (p, a) in _agains(_plan(settings, after, completed: done)))
          if (a.kind == WirdKind.evening && tonight(p)) p,
      ];
      expect(of({}), hasLength(1));
      // 00:05 is still the day of the 20th, on which it was finished.
      expect(of({WirdKind.evening}), isEmpty);
    });

    test('keeps its minutes across the change of clocks', () {
      for (final from in [DateTime(2027, 4, 25), DateTime(2027, 10, 25)]) {
        for (final (_, again) in _agains(_plan(_wirds(), from))) {
          final first = again.at.subtract(const Duration(minutes: 30));
          expect(again.at.difference(first).inMinutes, 30);
        }
      }
    });

    test('is kept, also when the time changes, and damage means off', () {
      final read = AppSettings.fromJson(_wirds(again: 60).toJson());
      expect(read.reminders[WirdKind.sleep]!.again, 60);
      expect(read.reminders[WirdKind.sleep]!.atMinute(1).again, 60);
      expect(read.reminders[WirdKind.sleep]!.after(PrayerTime.isha).again, 60);
      final json = _wirds(again: 7).toJson();
      expect(AppSettings.fromJson(json).reminders[WirdKind.sleep]!.again, 0);
    });
  });

  group('fasting', () {
    const both = SeasonSettings(mondayThursday: true, whiteDays: true);

    test('never in Ramadan, on the Eids or the days of Tashreeq', () {
      var seen = <FastingReason>{};
      for (var i = 0; i < 800; i++) {
        final date = _day(DateTime(2027, 1, 1), i);
        final hijri = hijriDateOf(date);
        final reasons = fastingReasons(date, both);
        seen = {...seen, ...reasons};
        final forbidden =
            hijri.month == 9 ||
            (hijri.month == 10 && hijri.day == 1) ||
            (hijri.month == 12 && hijri.day >= 10 && hijri.day <= 13);
        final wanted =
            !forbidden &&
            (date.weekday == DateTime.monday ||
                date.weekday == DateTime.thursday ||
                (hijri.day >= 13 && hijri.day <= 15));
        expect(reasons.isNotEmpty, wanted, reason: '${dayKey(date)} $hijri');
      }
      expect(seen, {...FastingReason.values});
    });

    test('each choice alone', () {
      for (var i = 0; i < 400; i++) {
        final date = _day(DateTime(2027, 1, 1), i);
        expect(
          fastingReasons(date, const SeasonSettings(mondayThursday: true)),
          isNot(contains(FastingReason.whiteDay)),
        );
        expect(
          fastingReasons(date, const SeasonSettings(whiteDays: true)),
          anyOf(isEmpty, [FastingReason.whiteDay]),
        );
      }
    });

    test('the correction of the Hijri date moves the white days', () {
      var date = DateTime(2027, 1, 1);
      while (hijriDateOf(date).month != 5 || hijriDateOf(date).day != 12) {
        date = _day(date, 1);
      }
      const white = SeasonSettings(whiteDays: true);
      expect(fastingReasons(date, white), isEmpty);
      expect(fastingReasons(date, white, adjustment: 1), isNotEmpty);
    });

    test('comes the evening before, once, with no city', () {
      const settings = AppSettings(seasons: both);
      for (var start = 0; start < 400; start += 7) {
        final now = _day(DateTime(2027, 1, 1), start);
        final all = allFastingReminders(now, settings).toList();
        expect({for (final f in all) f.id}.length, all.length);
        expect({for (final f in all) dayKey(f.at)}.length, all.length);
        for (final f in all) {
          // The wall clock, whatever the clocks did that week.
          expect((f.at.hour, f.at.minute), (20, 0));
          expect(fastingReasons(_day(f.at, 1), both), f.reasons);
          expect(f.id, inInclusiveRange(2080, 2099));
          expect(isPlannedId(f.id), isTrue);
        }
      }
    });

    test('is off at first, at the chosen time, and stops with all', () {
      final now = DateTime(2027, 3, 20);
      expect(allFastingReminders(now, const AppSettings()), isEmpty);
      expect(
        allFastingReminders(now, const AppSettings(seasons: both, muted: true)),
        isEmpty,
      );
      final settings = AppSettings(
        seasons: both.copyWith(fastingMinute: 21 * 60 + 30, enabled: false),
      );
      final first = allFastingReminders(now, settings).first;
      expect((first.at.hour, first.at.minute), (21, 30));
      expect(
        _plan(settings, now).map((p) => p.source),
        contains(isA<PlannedFasting>()),
      );
      final read = SeasonSettings.fromJson(settings.seasons.toJson());
      expect(read.toJson(), settings.seasons.toJson());
    });
  });

  group('imsak', () {
    const imsak = SeasonSettings(imsak: true);
    final now = _ramadan;

    test('only in Ramadan, with a city, before fajr', () {
      expect(
        allSeasonReminders(now, const AppSettings(seasons: imsak)),
        isEmpty,
      );
      expect(
        allSeasonReminders(
          DateTime(2027, 6, 1),
          AppSettings(prayer: cairo, seasons: imsak),
        ),
        isEmpty,
      );
      for (final minutes in SeasonSettings.imsakChoices) {
        final all = allSeasonReminders(
          now,
          AppSettings(
            prayer: cairo,
            seasons: imsak.copyWith(imsakBefore: minutes),
          ),
        ).toList();
        expect(all, isNotEmpty);
        for (final p in all) {
          expect(p.kind, SeasonReminder.imsak);
          expect(p.time, cairo.timesOn(p.time)[PrayerTime.fajr]);
          expect(p.time.difference(p.at).inMinutes, minutes);
          expect(p.id, inInclusiveRange(2060, 2079));
        }
      }
    });

    test('stays at its minute and suhoor gives way', () {
      final settings = AppSettings(
        prayer: cairo,
        prayerAlerts: const PrayerAlerts(enabled: true),
        seasons: imsak.copyWith(suhoor: true, suhoorBefore: 15),
      );
      final plan = _plan(settings, now);
      var checked = 0;
      for (final p in plan) {
        if (p.source case final PlannedSeason s) {
          if (s.kind == SeasonReminder.imsak) {
            checked++;
            // At most a minute, off a prayer alert of the same minute.
            expect(p.at.difference(s.at).inMinutes, inInclusiveRange(0, 1));
          } else {
            expect(p.at.isAfter(s.at), isFalse);
          }
        }
      }
      expect(checked, greaterThan(5));
    });
  });

  test('all of it together: ids apart, and the limit of the iPhone', () {
    final settings = _wirds().copyWith(
      prayer: cairo,
      prayerAlerts: const PrayerAlerts(enabled: true),
      seasons: const SeasonSettings(
        suhoor: true,
        imsak: true,
        iftar: true,
        friday: true,
        mondayThursday: true,
        whiteDays: true,
      ),
    );
    for (var start = -20; start < 60; start += 3) {
      final now = _day(_ramadan, start);
      final plan = _plan(settings, now);
      expect({for (final p in plan) p.id}.length, plan.length);
      expect(plan.every((p) => isPlannedId(p.id)), isTrue);
      final cut = soonest(plan, iosPlanLimit);
      expect(cut.length, iosPlanLimit);
      expect(cut.first.at, plan.first.at);
    }
  });
}
