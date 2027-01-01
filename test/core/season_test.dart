import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/hijri.dart';
import 'package:adhkari/core/prayer_times.dart';
import 'package:adhkari/core/season.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/reminders/notification_plan.dart';
import 'package:adhkari/features/reminders/prayer_planner.dart';
import 'package:adhkari/features/reminders/season_planner.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';

/// The first day of Ramadan 1448 by the calendar of the app.
final DateTime _first = () {
  var day = DateTime(2027, 1, 1);
  while (hijriDateOf(day).month != ramadanMonth) {
    day = DateTime(day.year, day.month, day.day + 1);
  }
  return day;
}();

final DateTime _last = () {
  var day = _first;
  while (hijriDateOf(DateTime(day.year, day.month, day.day + 1)).month ==
      ramadanMonth) {
    day = DateTime(day.year, day.month, day.day + 1);
  }
  return day;
}();

DateTime _day(DateTime from, int days) =>
    DateTime(from.year, from.month, from.day + days);

DateTime _at(DateTime date, int hour) =>
    DateTime(date.year, date.month, date.day, hour);

DateTime _time(DateTime date, PrayerTime prayer) =>
    cairo.timesOn(date)[prayer]!;

const _minute = Duration(minutes: 1);

SeasonMoment _moment(DateTime now, {int adjustment = 0}) =>
    seasonAt(now, prayer: cairo, adjustment: adjustment);

const _all = SeasonSettings(suhoor: true, iftar: true, friday: true);

void main() {
  test('Ramadan 1448 starts about 8 February 2027', () {
    expect(_first.difference(DateTime(2027, 2, 8)).inDays.abs(), lessThan(2));
  });

  group('Friday', () {
    final thursday = DateTime(2027, 1, 7);
    final friday = DateTime(2027, 1, 8);

    test('runs from maghrib to maghrib', () {
      final start = _time(thursday, PrayerTime.maghrib);
      final end = _time(friday, PrayerTime.maghrib);
      expect(_moment(start.subtract(_minute)).friday, isFalse);
      expect(_moment(start).friday, isTrue);
      expect(_moment(start).night, isTrue);
      expect(_moment(_at(friday, 0)).friday, isTrue);
      expect(_moment(_at(friday, 12)).night, isFalse);
      expect(_moment(end.subtract(_minute)).friday, isTrue);
      expect(_moment(end).friday, isFalse);
    });

    test('is the calendar day without a city', () {
      expect(seasonAt(_at(thursday, 23)).friday, isFalse);
      expect(seasonAt(_at(friday, 0)).friday, isTrue);
      expect(seasonAt(_at(friday, 23)).friday, isTrue);
      expect(seasonAt(_at(friday, 23)).night, isFalse);
    });

    test('holds through a whole year, clock changes too', () {
      for (var i = 0; i < 53; i++) {
        final eve = _day(thursday, i * 7);
        final start = _time(eve, PrayerTime.maghrib);
        expect(_moment(start).friday, isTrue, reason: dayKey(eve));
        expect(_moment(start.subtract(_minute)).friday, isFalse);
        final end = _time(_day(eve, 1), PrayerTime.maghrib);
        expect(_moment(end.subtract(_minute)).friday, isTrue);
        expect(_moment(end).friday, isFalse);
      }
    });
  });

  group('Ramadan', () {
    test('the evening before the first day already counts', () {
      final eve = _day(_first, -1);
      final maghrib = _time(eve, PrayerTime.maghrib);
      expect(_moment(maghrib.subtract(_minute)).ramadanDay, isNull);
      final night = _moment(maghrib);
      expect(night.ramadanDay, 1);
      expect(night.night, isTrue);
      expect(night.fasting, (iftar: false, at: _time(_first, PrayerTime.fajr)));
    });

    test('counts to fajr at night and to maghrib by day', () {
      final fajr = _time(_first, PrayerTime.fajr);
      final maghrib = _time(_first, PrayerTime.maghrib);
      expect(_moment(fajr.subtract(_minute)).fasting, (iftar: false, at: fajr));
      expect(_moment(fajr).fasting, (iftar: true, at: maghrib));
      expect(_moment(maghrib).ramadanDay, 2);
      expect(
        _moment(maghrib).fasting!.at,
        _time(_day(_first, 1), PrayerTime.fajr),
      );
    });

    test('ends at the last maghrib, into the Eid', () {
      final maghrib = _time(_last, PrayerTime.maghrib);
      expect(_moment(maghrib.subtract(_minute)).ramadanDay, isNotNull);
      expect(_moment(maghrib).ramadanDay, isNull);
      expect(_moment(maghrib).eid, Eid.fitr);
    });

    test('follows the correction of the date', () {
      for (final days in [1, 2]) {
        // A later Hijri date starts Ramadan sooner, an earlier one later.
        expect(
          _moment(_at(_day(_first, -days), 12), adjustment: days).ramadanDay,
          1,
        );
        expect(
          _moment(
            _at(_day(_first, -days - 1), 12),
            adjustment: days,
          ).ramadanDay,
          isNull,
        );
        expect(
          _moment(_at(_day(_first, days), 12), adjustment: -days).ramadanDay,
          1,
        );
        expect(
          _moment(
            _at(_day(_first, days - 1), 12),
            adjustment: -days,
          ).ramadanDay,
          isNull,
        );
      }
    });

    test('without a city there is the day and no countdown', () {
      final moment = seasonAt(_at(_first, 23));
      expect(moment.ramadanDay, 1);
      expect(moment.fasting, isNull);
    });
  });

  test('the two Eid days', () {
    var day = _day(_last, 1);
    expect(seasonAt(_at(day, 12)).eid, Eid.fitr);
    while (hijriDateOf(day).month != 12 || hijriDateOf(day).day != 10) {
      day = _day(day, 1);
    }
    expect(seasonAt(_at(day, 12)).eid, Eid.adha);
    expect(seasonAt(_at(_day(day, 1), 12)).eid, isNull);
  });

  test('Ramadan is near on the 29th and 30th of Shaban', () {
    for (var back = 2; back <= 5; back++) {
      final moment = seasonAt(_at(_day(_first, -back), 12));
      final day = moment.hijri.day;
      expect(moment.nearRamadan, day >= 29, reason: '$day');
    }
    expect(
      seasonAt(_at(_day(_first, -1), 12)).card,
      SeasonCardKind.nearRamadan,
    );
    expect(
      seasonAt(_at(_day(_first, -1), 12), adjustment: 1).card,
      SeasonCardKind.ramadan,
    );
  });

  test('al-Fitr has its card for three days', () {
    for (var i = 1; i <= 3; i++) {
      expect(seasonAt(_at(_day(_last, i), 12)).card, SeasonCardKind.eid);
    }
    expect(seasonAt(_at(_day(_last, 4), 12)).eid, isNull);
    // One day late by the moon: the Eid goes back to Ramadan.
    expect(
      seasonAt(_at(_day(_last, 1), 12), adjustment: -1).card,
      SeasonCardKind.ramadan,
    );
  });

  group('reminders', () {
    final now = _at(_first, 0);
    final settings = AppSettings(prayer: cairo, seasons: _all);
    List<PlannedSeason> plan(AppSettings s, [DateTime? from]) =>
        allSeasonReminders(from ?? now, s).toList();

    test('are off until asked for, and need a city', () {
      expect(plan(AppSettings(prayer: cairo)), isEmpty);
      expect(plan(const AppSettings(seasons: _all)), isEmpty);
      expect(plan(settings.copyWith(muted: true)), isEmpty);
      expect(
        plan(settings.copyWith(seasons: _all.copyWith(enabled: false))),
        isEmpty,
      );
    });

    test('come the chosen minutes before fajr and maghrib', () {
      final chosen = settings.copyWith(
        seasons: _all.copyWith(
          suhoorBefore: 90,
          iftarBefore: 5,
          fridayBefore: 120,
        ),
      );
      for (final p in plan(chosen)) {
        final (prayer, minutes) = switch (p.kind) {
          SeasonReminder.suhoor => (PrayerTime.fajr, 90),
          SeasonReminder.iftar => (PrayerTime.maghrib, 5),
          SeasonReminder.friday => (PrayerTime.maghrib, 120),
          // Off here: test/core/reminders_extra_test.dart has it.
          SeasonReminder.imsak => (PrayerTime.fajr, 10),
        };
        expect(p.time, _time(p.time, prayer));
        expect(p.time.difference(p.at).inMinutes, minutes);
        if (p.kind == SeasonReminder.friday) {
          expect(p.time.weekday, DateTime.friday);
        } else {
          expect(hijriDateOf(p.time).month, ramadanMonth);
        }
      }
    });

    test('suhoor and iftar only in Ramadan, Friday all year', () {
      final june = plan(settings, DateTime(2027, 6, 1));
      expect({for (final p in june) p.kind}, {SeasonReminder.friday});
    });

    test('ids are apart from every other and never shared', () {
      for (var start = 0; start < 40; start++) {
        final ids = [for (final p in plan(settings, _day(now, start))) p.id];
        expect(ids.toSet().length, ids.length);
        for (final id in ids) {
          expect(id, inInclusiveRange(1940, 1999));
          expect(isPlannedId(id), isTrue);
          expect(isPrayerId(id), isFalse);
        }
      }
    });

    test('give way only by coming earlier, and fit the iPhone limit', () {
      final busy = settings.copyWith(
        prayerAlerts: const PrayerAlerts(enabled: true),
        seasons: _all,
      );
      final all = upcoming(
        planAll(
          now: now,
          settings: busy,
          content: devContent,
          facts: const ReminderFacts(),
        ),
        now,
      );
      final seasons = [
        for (final p in all)
          if (p.source is PlannedSeason) p,
      ];
      expect(seasons, isNotEmpty);
      for (final item in seasons) {
        final source = item.source as PlannedSeason;
        expect(item.at.isAfter(source.at), isFalse);
        expect(source.at.difference(item.at).inMinutes, lessThanOrEqualTo(120));
        expect(item.at.isBefore(source.time), isTrue);
      }
      expect(soonest(all, iosPlanLimit).length, iosPlanLimit);
    });
  });

  test('the choices are kept, and damaged ones fall back', () {
    const chosen = SeasonSettings(
      enabled: false,
      suhoor: true,
      suhoorBefore: 60,
      friday: true,
      ramadanAsked: true,
    );
    final read = SeasonSettings.fromJson(chosen.toJson());
    expect(read.toJson(), chosen.toJson());
    final damaged = SeasonSettings.fromJson({'suhoorBefore': 7, 'iftar': 'x'});
    expect(damaged.toJson(), const SeasonSettings().toJson());
  });
}
