/// What the home screen says about Ramadan: how far it is, or which of its days
/// this is. Pure, so that it can be tested.
library;

import 'package:adhkari/core/hijri.dart';
import 'package:adhkari/core/prayer_times.dart';
import 'package:adhkari/core/season.dart';

/// How long before Ramadan it begins to be counted down to.
const ramadanCountdownDays = 60;

/// [day] of Ramadan, or [left] days until it. Null when it is farther than
/// [ramadanCountdownDays]. A day of Ramadan begins at maghrib, as in
/// [seasonAt]; the days left are calendar days, like the date in the header.
({int? day, int? left})? ramadanAt(
  DateTime now, {
  PrayerSettings? prayer,
  int Function(DateTime date)? shift,
}) {
  final today = seasonAt(now, prayer: prayer, shift: shift).ramadanDay;
  if (today != null) return (day: today, left: null);
  for (var ahead = 1; ahead <= ramadanCountdownDays; ahead++) {
    // Calendar arithmetic, not Duration: a day can last 23 or 25 hours.
    final date = DateTime(now.year, now.month, now.day + ahead);
    final hijri = hijriDateOf(date, adjustment: shift?.call(date) ?? 0);
    if (hijri.month == ramadanMonth) return (day: null, left: ahead);
  }
  return null;
}
