import 'package:adhkari/app/tokens.dart';

/// The groups of adhkar tied to a part of the day or an occasion.
enum WirdKind {
  morning('morning'),
  evening('evening'),
  sleep('sleep'),
  waking('waking'),
  afterPrayer('after_prayer');

  const WirdKind(this.category);

  /// Name used in the content file, the database and routes.
  final String category;

  static WirdKind? fromCategory(String? value) {
    for (final kind in values) {
      if (kind.category == value) return kind;
    }
    return null;
  }

  /// The kinds that follow the clock and can have a reminder.
  static const timed = [morning, evening, sleep];
}

/// When each part of the day starts, in minutes after midnight.
class DayBounds {
  const DayBounds({
    this.morning = 4 * 60,
    this.evening = 15 * 60,
    this.sleep = 21 * 60,
  });

  final int morning;
  final int evening;
  final int sleep;

  /// The same evening and sleep rules with a morning and an evening that follow
  /// the prayer times of one day.
  DayBounds startingAt({required int morning, required int evening}) =>
      DayBounds(morning: morning, evening: evening, sleep: sleep);

  bool get isValid => 0 <= morning && morning < evening && evening < sleep;

  WirdKind kindAt(DateTime time) {
    final minute = time.hour * 60 + time.minute;
    if (minute < morning || minute >= sleep) return WirdKind.sleep;
    return minute < evening ? WirdKind.morning : WirdKind.evening;
  }

  /// The day a reading belongs to. Reading after midnight but before the
  /// morning starts still counts for the previous day.
  String dayKeyAt(DateTime time) {
    final minute = time.hour * 60 + time.minute;
    // Calendar arithmetic, not Duration: a day can last 23 or 25 hours.
    return dayKey(
      minute < morning
          ? DateTime(time.year, time.month, time.day - 1)
          : DateTime(time.year, time.month, time.day),
    );
  }

  DayLight lightAt(DateTime time) {
    final minute = time.hour * 60 + time.minute;
    return switch (kindAt(time)) {
      WirdKind.morning =>
        minute < (morning + evening) / 2 ? DayLight.morning : DayLight.day,
      WirdKind.evening =>
        minute < (evening + sleep) / 2 ? DayLight.afternoon : DayLight.evening,
      _ => DayLight.night,
    };
  }

  /// How far the light has travelled along the arc, from 0 to 1. The night
  /// gets its own pass.
  double arcProgressAt(DateTime time) {
    final minute = time.hour * 60 + time.minute;
    if (minute >= morning && minute < sleep) {
      return (minute - morning) / (sleep - morning);
    }
    const fullDay = 24 * 60;
    final sinceSleep = (minute - sleep + fullDay) % fullDay;
    return sinceSleep / (fullDay - sleep + morning);
  }
}

String dayKey(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

DateTime parseDayKey(String key) {
  final parts = key.split('-').map(int.parse).toList();
  return DateTime(parts[0], parts[1], parts[2]);
}

String addDays(String key, int days) {
  final date = parseDayKey(key);
  return dayKey(DateTime(date.year, date.month, date.day + days));
}

/// Whole calendar days from [from] to [to].
int daysBetween(String from, String to) {
  DateTime utc(String key) {
    final date = parseDayKey(key);
    return DateTime.utc(date.year, date.month, date.day);
  }

  return utc(to).difference(utc(from)).inDays;
}
