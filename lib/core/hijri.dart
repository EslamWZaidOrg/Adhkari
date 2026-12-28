import 'package:hijri/hijri_calendar.dart';

/// A date of the Umm al-Qura calendar.
class HijriDate {
  const HijriDate(this.year, this.month, this.day);

  final int year;

  /// From 1 (Muharram) to 12.
  final int month;
  final int day;

  @override
  bool operator ==(Object other) =>
      other is HijriDate &&
      other.year == year &&
      other.month == month &&
      other.day == day;

  @override
  int get hashCode => Object.hash(year, month, day);

  @override
  String toString() => '$year-$month-$day';
}

// The days the tables of the package cover, with a margin for the adjustment.
final _first = DateTime.utc(1938);
final _last = DateTime.utc(2076, 12, 31);

/// The Hijri date of the calendar day of [date], moved by [adjustment] days.
/// The time of day is ignored: the day does not change at sunset here.
/// A date outside the tables (1938 to 2076) is moved to their nearest end.
HijriDate hijriDateOf(DateTime date, {int adjustment = 0}) {
  // Calendar arithmetic in UTC, where every day has 24 hours.
  var day = DateTime.utc(date.year, date.month, date.day + adjustment);
  if (day.isBefore(_first)) day = _first;
  if (day.isAfter(_last)) day = _last;
  // fromDate only fills the new object. The global language of the package is
  // never set.
  final hijri = HijriCalendar.fromDate(day);
  return HijriDate(hijri.hYear, hijri.hMonth, hijri.hDay);
}
