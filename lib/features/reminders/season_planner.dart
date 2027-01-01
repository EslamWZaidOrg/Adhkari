/// The reminders of the seasons: imsak, suhoor and iftar in Ramadan, one before
/// the maghrib of Friday, and the evening before a day of fasting. Pure, so that
/// it can be tested.
library;

import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/hijri.dart';
import 'package:adhkari/core/prayer_times.dart';
import 'package:adhkari/core/season.dart';
import 'package:adhkari/core/settings.dart';

/// Planned this far ahead. They stop if the app is not opened for so long.
const seasonDays = 14;

/// Ids from 1940 to 1999: three for each of twenty days, more than are planned.
/// Imsak came later: 2060 to 2079, and the days of fasting 2080 to 2099.
const _base = 1940;
const _imsakBase = 2060;
const _fastingBase = 2080;
const _idDays = 20;

enum SeasonReminder { suhoor, iftar, friday, imsak }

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
      if (ramadan && seasons.imsak)
        (SeasonReminder.imsak, PrayerTime.fajr, seasons.imsakBefore),
      if (ramadan && seasons.iftar)
        (SeasonReminder.iftar, PrayerTime.maghrib, seasons.iftarBefore),
      if (date.weekday == DateTime.friday && seasons.friday)
        (SeasonReminder.friday, PrayerTime.maghrib, seasons.fridayBefore),
    ];
    if (wanted.isEmpty) continue;
    final times = city.timesOn(date);
    final slot = daysBetween('2000-01-01', dayKey(date)) % _idDays;
    for (final (kind, prayer, before) in wanted) {
      final time = times[prayer]!;
      yield PlannedSeason(
        kind == SeasonReminder.imsak
            ? _imsakBase + slot
            : _base + slot * 3 + kind.index,
        kind,
        time.subtract(Duration(minutes: before)),
        time,
      );
    }
  }
}

enum FastingReason { monday, thursday, whiteDay }

/// Why [date] is a day to remind of fasting, by the choices in [seasons]. None
/// in Ramadan, on the two Eids and on the days of Tashreeq.
List<FastingReason> fastingReasons(
  DateTime date,
  SeasonSettings seasons, {
  int adjustment = 0,
}) {
  final hijri = hijriDateOf(date, adjustment: adjustment);
  final skipped =
      hijri.month == ramadanMonth ||
      (hijri.month == 10 && hijri.day == 1) ||
      (hijri.month == 12 && hijri.day >= 10 && hijri.day <= 13);
  if (skipped) return const [];
  return [
    if (seasons.mondayThursday && date.weekday == DateTime.monday)
      FastingReason.monday,
    if (seasons.mondayThursday && date.weekday == DateTime.thursday)
      FastingReason.thursday,
    if (seasons.whiteDays && hijri.day >= 13 && hijri.day <= 15)
      FastingReason.whiteDay,
  ];
}

/// One reminder the evening before a day of fasting, however many reasons.
class PlannedFasting {
  const PlannedFasting(this.id, this.reasons, this.at);

  final int id;
  final List<FastingReason> reasons;

  /// When to notify, local time.
  final DateTime at;
}

/// From yesterday to the end of the planned days. No city is needed.
Iterable<PlannedFasting> allFastingReminders(
  DateTime now,
  AppSettings settings, [
  int Function(DateTime date)? shift,
]) sync* {
  final seasons = settings.seasons;
  if (settings.muted || !seasons.anyFasting) return;
  final minute = seasons.fastingMinute;
  for (var i = -1; i < seasonDays; i++) {
    // Calendar fields, so the wall-clock time survives DST changes.
    final fast = DateTime(now.year, now.month, now.day + i + 1);
    final reasons = fastingReasons(
      fast,
      seasons,
      adjustment: shift?.call(fast) ?? settings.hijriAdjustment,
    );
    if (reasons.isEmpty) continue;
    yield PlannedFasting(
      _fastingBase + daysBetween('2000-01-01', dayKey(fast)) % _idDays,
      reasons,
      DateTime(now.year, now.month, now.day + i, minute ~/ 60, minute % 60),
    );
  }
}
