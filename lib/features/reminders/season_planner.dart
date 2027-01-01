/// The reminders of the seasons: suhoor and iftar in Ramadan, and one before the
/// maghrib of Friday. Pure, so that it can be tested.
library;

import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/hijri.dart';
import 'package:adhkari/core/prayer_times.dart';
import 'package:adhkari/core/season.dart';
import 'package:adhkari/core/settings.dart';

/// Planned this far ahead. They stop if the app is not opened for so long.
const seasonDays = 14;

/// Ids from 1940 to 1999: three for each of twenty days, more than are planned.
const _base = 1940;
const _idDays = 20;

enum SeasonReminder { suhoor, iftar, friday }

class PlannedSeason {
  const PlannedSeason(this.id, this.kind, this.at, this.time);

  final int id;
  final SeasonReminder kind;

  /// When to notify, local time.
  final DateTime at;

  /// The fajr or maghrib that it comes before.
  final DateTime time;
}

/// Every reminder from yesterday to the end of the planned days. They need a
/// city, whose fajr and maghrib they follow.
Iterable<PlannedSeason> allSeasonReminders(
  DateTime now,
  AppSettings settings, [
  int Function(DateTime date)? shift,
]) sync* {
  final city = settings.prayer;
  final seasons = settings.seasons;
  if (settings.muted || city == null || !seasons.anyReminder) return;
  for (var i = -1; i < seasonDays; i++) {
    final date = DateTime(now.year, now.month, now.day + i);
    final ramadan =
        hijriDateOf(
          date,
          adjustment: shift?.call(date) ?? settings.hijriAdjustment,
        ).month ==
        ramadanMonth;
    final wanted = [
      if (ramadan && seasons.suhoor)
        (SeasonReminder.suhoor, PrayerTime.fajr, seasons.suhoorBefore),
      if (ramadan && seasons.iftar)
        (SeasonReminder.iftar, PrayerTime.maghrib, seasons.iftarBefore),
      if (date.weekday == DateTime.friday && seasons.friday)
        (SeasonReminder.friday, PrayerTime.maghrib, seasons.fridayBefore),
    ];
    if (wanted.isEmpty) continue;
    final times = city.timesOn(date);
    final first =
        _base +
        daysBetween('2000-01-01', dayKey(date)) %
            _idDays *
            SeasonReminder.values.length;
    for (final (kind, prayer, before) in wanted) {
      final time = times[prayer]!;
      yield PlannedSeason(
        first + kind.index,
        kind,
        time.subtract(Duration(minutes: before)),
        time,
      );
    }
  }
}
