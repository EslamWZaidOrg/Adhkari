/// A khatma: reading a range of the Quran over days. The part of today, what
/// counts as read, and the dates of the plans. Pure, so that it can be tested.
///
/// Verses are counted from 0 over the whole text, and ranges include both ends.
library;

import 'dart:math';

import 'package:adhkari/core/database.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/hijri.dart';
import 'package:adhkari/core/quran.dart';
import 'package:drift/drift.dart' show Value;

/// The choices of a plan of some minutes a day.
const khatmaMinuteChoices = [5, 10, 15, 20, 30, 45, 60];

/// Reading the mushaf is slower than reciting a dhikr that is known by heart,
/// from which the pace of the user is learned.
const _recitationSlowness = 1.25;

/// What the planner needs of the text: where the pages end and how many words
/// come before each verse.
class KhatmaText {
  KhatmaText._(this.pageEnds, this._wordsBefore);

  /// Null without Tanzil's metadata, which holds the pages.
  static KhatmaText? of(QuranText quran) {
    final starts = quran.meta?.pageStarts;
    if (starts == null || starts.isEmpty) return null;
    final before = <int>[0];
    for (final surah in quran.surahs) {
      for (final verse in surah.verses) {
        var words = 1;
        for (var i = 0; i < verse.length; i++) {
          if (verse.codeUnitAt(i) == 0x20) words++;
        }
        before.add(before.last + words);
      }
    }
    return KhatmaText._([
      for (final start in starts.skip(1)) quran.indexOf(start) - 1,
      quran.length - 1,
    ], before);
  }

  /// The last verse of each page, in order.
  final List<int> pageEnds;
  final List<int> _wordsBefore;

  int get length => _wordsBefore.length - 1;

  /// The words of the verses [from] to [to].
  int words(int from, int to) =>
      to < from ? 0 : _wordsBefore[to + 1] - _wordsBefore[from];

  /// The page of the verse at [index], from 1.
  int pageOf(int index) {
    var low = 0;
    var high = pageEnds.length - 1;
    while (low < high) {
      final middle = (low + high) >> 1;
      if (pageEnds[middle] < index) {
        low = middle + 1;
      } else {
        high = middle;
      }
    }
    return low + 1;
  }

  int firstOfPage(int page) => page <= 1 ? 0 : pageEnds[page - 2] + 1;

  int lastOfPage(int page) => pageEnds[page - 1];

  /// The verses [from] to [to] counted in pages: a part of a page counts as its
  /// share of the verses of that page.
  double pages(int from, int to) {
    if (to < from) return 0;
    var sum = 0.0;
    for (var page = pageOf(from); page <= pageOf(to); page++) {
      final first = firstOfPage(page);
      final last = lastOfPage(page);
      sum += (min(to, last) - max(from, first) + 1) / (last - first + 1);
    }
    return sum;
  }

  /// The page end in [from]..[to], or [to], where the size of the verses from
  /// [from] comes nearest to [target]. Never before the end of the first page.
  int cut(
    int from,
    int to,
    double target,
    double Function(int from, int to) size,
  ) {
    var end = min(lastOfPage(pageOf(from)), to);
    var best = (size(from, end) - target).abs();
    var sum = size(from, end);
    while (end < to) {
      final next = min(lastOfPage(pageOf(end + 1)), to);
      sum += size(end + 1, next);
      final off = (sum - target).abs();
      if (off > best) break;
      best = off;
      end = next;
    }
    return end;
  }
}

/// How long a reading of the Quran takes this user, in seconds a word.
double khatmaPace(double secondsPerWord) =>
    secondsPerWord * _recitationSlowness;

/// How many days [minutes] a day take for the verses [from] to [to].
int daysForMinutes(
  KhatmaText text,
  int from,
  int to,
  int minutes,
  double secondsPerWord,
) {
  final daily = minutes * 60 / khatmaPace(secondsPerWord);
  return max(1, (text.words(from, to) / daily).ceil());
}

/// Where a reading of [minutes] that starts at [from] ends: at the end of a
/// page, never after [to] and never before the end of the first page.
int minutesEnd(
  KhatmaText text,
  int from,
  int to,
  int minutes,
  double secondsPerWord,
) => text.cut(
  from,
  to,
  minutes * 60 / khatmaPace(secondsPerWord),
  (a, b) => text.words(a, b).toDouble(),
);

/// What is to be read on one day.
class KhatmaPart {
  const KhatmaPart({
    required this.from,
    required this.to,
    required this.done,
    required this.upcoming,
  });

  final int from;
  final int to;

  /// Read to its end.
  final bool done;

  /// The plan begins on a later day.
  final bool upcoming;
}

extension KhatmaState on Khatma {
  /// The first verse that was not read yet.
  int get next => (reachedIndex ?? fromIndex - 1) + 1;

  bool get finished => next > toIndex;

  bool get paused => pausedDay != null;

  /// Reading and reminding go on: not finished and not paused.
  bool get running => !finished && !paused;

  /// The share that was read, from 0 to 1.
  double get fraction =>
      ((next - fromIndex) / (toIndex - fromIndex + 1)).clamp(0.0, 1.0);
}

/// The part of [day], or null for a plan that is paused or was finished before
/// that day.
///
/// It is cut from where the day began, so that it stays the same while it is
/// read, and what is left is spread over the days left: a missed day and extra
/// reading need nothing else.
KhatmaPart? todayPart(
  KhatmaText text,
  Khatma khatma, {
  required String day,
  required double secondsPerWord,
}) {
  if (khatma.paused) return null;
  final readToday = khatma.progressDay == day && khatma.dayStart != null;
  final from = readToday ? khatma.dayStart! : khatma.next;
  final to = khatma.toIndex;
  if (from > to) return null;
  final upcoming = day.compareTo(khatma.startDay) < 0;
  final int end;
  if (khatma.endDay case final last?) {
    final first = upcoming ? khatma.startDay : day;
    var left = daysBetween(first, last) + 1;
    final double target;
    if (left >= 1) {
      target = text.pages(from, to) / left;
    } else {
      // Past the chosen day: the pace of the plan, not all of it at once.
      final days = max(1, daysBetween(khatma.startDay, last) + 1);
      target = text.pages(khatma.fromIndex, to) / days;
      left = 2;
    }
    end = left == 1 ? to : text.cut(from, to, target, text.pages);
  } else {
    final minutes = khatma.minutesPerDay ?? khatmaMinuteChoices[1];
    end = minutesEnd(text, from, to, minutes, secondsPerWord);
  }
  return KhatmaPart(
    from: from,
    to: end,
    done: khatma.next > end,
    upcoming: upcoming,
  );
}

/// [khatma] after the verses [from] to [to] were read on [day], or null when
/// that does not move it: only a reading that goes on from its place does.
Khatma? khatmaAfterReading(Khatma khatma, int from, int to, String day) {
  final next = khatma.next;
  if (khatma.finished || from > next || to < next) return null;
  return markedUpTo(khatma, min(to, khatma.toIndex), day);
}

/// [khatma] with everything up to [index] read, as the user said on [day]. An
/// earlier index takes a mistake back.
Khatma markedUpTo(Khatma khatma, int index, String day) {
  final reached = index.clamp(khatma.fromIndex - 1, khatma.toIndex);
  final newDay = khatma.progressDay != day || khatma.dayStart == null;
  final start = min(newDay ? khatma.next : khatma.dayStart!, reached + 1);
  return khatma.copyWith(
    reachedIndex: Value(reached < khatma.fromIndex ? null : reached),
    progressDay: Value(day),
    dayStart: Value(start),
    finishedAt: Value(
      reached < khatma.toIndex ? null : khatma.finishedAt ?? parseDayKey(day),
    ),
  );
}

Khatma pausedKhatma(Khatma khatma, String day) =>
    khatma.copyWith(pausedDay: Value(day));

/// The end moves by the days of the pause, so that the parts stay as they were.
Khatma resumedKhatma(Khatma khatma, String day) {
  final since = khatma.pausedDay;
  if (since == null) return khatma;
  final away = max(0, daysBetween(since, day));
  return khatma.copyWith(
    pausedDay: const Value(null),
    endDay: Value(khatma.endDay == null ? null : addDays(khatma.endDay!, away)),
  );
}

/// The days of a plan "in Ramadan": from its first day, or from [today] when it
/// has begun, to its last. Null outside it and its two weeks before.
({String start, String end})? ramadanPlan(
  String today, {
  int adjustment = 0,
  int Function(DateTime date)? shift,
}) {
  HijriDate hijri(String day) {
    final date = parseDayKey(day);
    return hijriDateOf(date, adjustment: shift?.call(date) ?? adjustment);
  }

  final now = hijri(today);
  if (!(now.month == 9 || now.month == 8 && now.day >= 15)) return null;
  var start = today;
  while (hijri(start).month != 9) {
    start = addDays(start, 1);
  }
  var end = start;
  while (hijri(addDays(end, 1)).month == 9) {
    end = addDays(end, 1);
  }
  return (start: start, end: end);
}
