/// Which prayer notifications to schedule. Pure, so that it can be tested.
library;

import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/prayer_times.dart';
import 'package:adhkari/core/settings.dart';

/// Planned this far ahead. They stop if the app is not opened for so long.
const prayerDays = 14;

/// What Android plays itself is handed over further ahead, so that the adhan
/// goes on for who does not open the app for weeks.
const nativePrayerDays = 35;

/// Ids from 1300 to 1399 for the alerts at the time of a prayer, and from 1600
/// to 1699 for the ones before it.
const _prayerBase = 1300;
const _earlyBase = 1600;

/// More days than are planned, so that two planned days never share an id.
const _idDays = 20;

/// How long after its time an alert may still be on its way: Android may
/// deliver an inexact alarm late, and it must not be cancelled meanwhile.
const prayerLateness = Duration(hours: 1);

bool isPrayerId(int id) =>
    (id >= _prayerBase && id < _prayerBase + 100) ||
    (id >= _earlyBase && id < _earlyBase + 100);

class PlannedPrayer {
  const PlannedPrayer(
    this.id,
    this.prayer,
    this.at,
    this.time, {
    this.sound = PrayerSound.tone,
  });

  final int id;
  final PrayerTime prayer;

  /// When to notify, local time.
  final DateTime at;

  /// The time of the prayer itself.
  final DateTime time;

  /// What is heard with it: the short tone, the spoken words, or at the time
  /// an adhan.
  final PrayerSound sound;

  /// Whether it comes ahead of the prayer.
  bool get early => at.isBefore(time);
}

/// Every alert of the calendar days from yesterday, whose isha may fall after
/// midnight, to the end of the planned days.
Iterable<PlannedPrayer> allPrayerAlerts(
  DateTime now,
  AppSettings settings, {
  bool recordings = true,
  int days = prayerDays,
}) sync* {
  final city = settings.prayer;
  final alerts = settings.prayerAlerts;
  if (settings.muted || city == null || !alerts.enabled) return;
  for (var i = -1; i < days; i++) {
    final date = DateTime(now.year, now.month, now.day + i);
    final offset = daysBetween('2000-01-01', dayKey(date)) % _idDays * 5;
    final times = city.timesOn(date);
    for (final (slot, prayer) in PrayerAlerts.allPrayers.indexed) {
      if (!alerts.rings(prayer)) continue;
      final time = times[prayer]!;
      if (alerts.early) {
        yield PlannedPrayer(
          _earlyBase + offset + slot,
          prayer,
          time.subtract(Duration(minutes: alerts.before)),
          time,
          sound: alerts.spokenEarly.contains(prayer)
              ? PrayerSound.voice
              : PrayerSound.tone,
        );
      }
      var sound = alerts.heardAt(prayer);
      // Switched off by the owner: the short tone instead.
      if (!recordings && sound.isAdhan) sound = PrayerSound.tone;
      if (sound != PrayerSound.none) {
        yield PlannedPrayer(
          _prayerBase + offset + slot,
          prayer,
          time,
          time,
          sound: sound,
        );
      }
    }
  }
}

List<PlannedPrayer> planPrayers({
  required DateTime now,
  required AppSettings settings,
}) => [
  for (final alert in allPrayerAlerts(now, settings))
    if (alert.at.isAfter(now)) alert,
];

/// The moments a prayer notification is due on the calendar day of [date] and
/// around it, for the other notifications to keep away from.
List<DateTime> prayerAlertTimes(AppSettings settings, DateTime date) {
  final city = settings.prayer;
  final alerts = settings.prayerAlerts;
  if (city == null || !alerts.enabled) return const [];
  return [
    for (final offset in [-1, 0, 1])
      for (final MapEntry(key: prayer, value: time)
          in city
              .timesOn(DateTime(date.year, date.month, date.day + offset))
              .entries)
        if (alerts.rings(prayer)) ...[
          if (alerts.early) time.subtract(Duration(minutes: alerts.before)),
          if (alerts.heardAt(prayer) != PrayerSound.none) time,
        ],
  ];
}
