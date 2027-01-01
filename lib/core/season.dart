/// Which season holds at a moment: Friday, Ramadan and the two Eid days. Pure,
/// so that it can be tested.
library;

import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/hijri.dart';
import 'package:adhkari/core/prayer_times.dart';

const ramadanMonth = 9;

enum Eid { fitr, adha }

/// The one card of the season that the home screen shows.
enum SeasonCardKind { ramadan, eid, nearRamadan, friday }

/// The fast of Ramadan counts down to [at]: to maghrib while it lasts, and to
/// fajr through the night.
typedef FastingTarget = ({bool iftar, DateTime at});

class SeasonMoment {
  const SeasonMoment({
    required this.hijri,
    required this.friday,
    required this.night,
    this.fasting,
  });

  /// The date of the Islamic day, which begins at maghrib.
  final HijriDate hijri;

  /// From the maghrib of Thursday to the maghrib of Friday.
  final bool friday;

  /// Between maghrib and fajr. False without a city, which cannot tell.
  final bool night;

  /// Only in Ramadan and with a city.
  final FastingTarget? fasting;

  /// The day of Ramadan, or null in other months.
  int? get ramadanDay => hijri.month == ramadanMonth ? hijri.day : null;

  /// Al-Fitr for its three days, in which a country that saw the moon later
  /// can still correct the date.
  Eid? get eid => switch ((hijri.month, hijri.day)) {
    (10, <= 3) => Eid.fitr,
    (12, 10) => Eid.adha,
    _ => null,
  };

  /// The 29th and 30th of Shaban, when some countries begin a day earlier.
  bool get nearRamadan => hijri.month == ramadanMonth - 1 && hijri.day >= 29;

  SeasonCardKind? get card {
    if (ramadanDay != null) return SeasonCardKind.ramadan;
    if (eid != null) return SeasonCardKind.eid;
    if (nearRamadan) return SeasonCardKind.nearRamadan;
    return friday ? SeasonCardKind.friday : null;
  }
}

/// [adjustment] is the correction of the Hijri date in days, or [shift] gives the
/// one of the day that is looked at. Without a
/// city, and where its times fall on another calendar day (the far north, or a
/// phone in another time zone), the day is the calendar day.
SeasonMoment seasonAt(
  DateTime now, {
  PrayerSettings? prayer,
  int adjustment = 0,
  int Function(DateTime date)? shift,
}) {
  final times = prayer?.timesOn(now);
  DateTime? today(PrayerTime time) {
    final at = times?[time];
    return at != null && dayKey(at) == dayKey(now) ? at : null;
  }

  final fajr = today(PrayerTime.fajr);
  final maghrib = today(PrayerTime.maghrib);
  final evening = maghrib != null && !now.isBefore(maghrib);
  // Calendar arithmetic, not Duration: a day can last 23 or 25 hours.
  final date = DateTime(now.year, now.month, now.day + (evening ? 1 : 0));
  final hijri = hijriDateOf(date, adjustment: shift?.call(date) ?? adjustment);
  final dawn = fajr != null && now.isBefore(fajr);

  FastingTarget? fasting;
  if (hijri.month == ramadanMonth && fajr != null && maghrib != null) {
    fasting = dawn
        ? (iftar: false, at: fajr)
        : !evening
        ? (iftar: true, at: maghrib)
        : (iftar: false, at: prayer!.timesOn(date)[PrayerTime.fajr]!);
  }

  return SeasonMoment(
    hijri: hijri,
    friday: date.weekday == DateTime.friday,
    night: dawn || evening,
    fasting: fasting,
  );
}
