/// The next prayer and the time left until it, without any UI.
library;

import 'package:adhkari/core/prayer_times.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';

/// Whole minutes from [now] to [at], rounded up so that the countdown does not
/// reach zero before the time has come.
int minutesUntil(DateTime now, DateTime at) {
  final seconds = at.difference(now).inSeconds;
  return seconds <= 0 ? 0 : (seconds + 59) ~/ 60;
}

/// "in 2 h 5 min", in the language and digits of the app.
String countdownLabel(
  AppLocalizations l10n,
  AppSettings settings,
  DateTime now,
  DateTime at,
) {
  final total = minutesUntil(now, at);
  final minutes = settings.number(total % 60);
  return l10n.inTime(
    total < 60
        ? l10n.minutesOnly(minutes)
        : l10n.hoursMinutes(settings.number(total ~/ 60), minutes),
  );
}

/// The next prayer and all the times of the day it belongs to: after Isha
/// that is tomorrow.
({PrayerTime next, DateTime at, Map<PrayerTime, DateTime> day}) upcomingPrayer(
  PrayerSettings prayer,
  DateTime now,
) {
  final (next, at) = prayer.nextAfter(now);
  var day = prayer.timesOn(now);
  for (var offset = 1; day[next] != at && offset <= 2; offset++) {
    day = prayer.timesOn(DateTime(now.year, now.month, now.day + offset));
  }
  return (next: next, at: at, day: day);
}
