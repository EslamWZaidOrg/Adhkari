/// Which record is offered to be shared: one for every day, and one for each of
/// the two weekly pictures. Pure, so that it can be tested.
library;

import 'package:adhkari/core/arabic_text.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/prayer_times.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/suggestions/rotation.dart';
import 'package:adhkari/features/suggestions/suggestion_pool.dart';

export 'package:adhkari/core/settings.dart' show ShareSlot;

/// The records that suit Thursday evening and Friday, in the order in which
/// they are used. Ids only: the words come from the content. A test keeps them
/// in the content and short enough for a picture.
const weeklyShareIds = [
  // About the prayers upon the Prophet.
  'hadith-65928',
  // About Friday.
  'hadith-3711',
  // The prayers upon the Prophet, as said in the morning and evening. Withheld
  // from every build until a reviewer approves it, and skipped until then.
  'morning-evening-029',
  // About asking God on Friday.
  'hadith-65755',
  // About the prayers upon the Prophet.
  'hadith-5403',
  // About coming to the Friday prayer.
  'hadith-5433',
  // The prayers upon the Prophet, as said in the prayer.
  'hadith-5377',
  // About Friday among the other regular acts of worship.
  'hadith-3591',
  // About the prayers upon the Prophet.
  'hadith-3350',
  // Short supplications of the Quran, for a day of asking.
  'quran-2-201',
  'quran-3-8',
  'quran-25-74',
  'quran-14-40',
  'quran-7-23',
];

/// The longest text that still makes a large, airy picture, in letters without
/// marks. A test checks every record of the pool with the sizes of a Status.
const maxPictureLetters = 220;

/// What the daily picture is chosen from: short records of the general
/// sections, with their grade or from the Quran while there are enough, and
/// without the weekly ones, so that no two days in a row are alike.
List<Dhikr> dailySharePool(ContentLibrary content) {
  final all = suggestionPool(content);
  var short = [
    for (final d in all)
      if (normalizeForSearch(d.text).replaceAll(' ', '').length <=
          maxPictureLetters)
        d,
  ];
  // Better a long one than none.
  if (short.isEmpty) short = all;
  final graded = [
    for (final d in short)
      if (d.isQuran || (d.source != null && d.grade != null)) d,
  ];
  final good = graded.length >= _enough ? graded : short;
  final others = [
    for (final d in good)
      if (!weeklyShareIds.contains(d.id)) d,
  ];
  final pool = others.length >= _enough ? others : good;
  int rank(Dhikr d) => stableHash('share:${d.id}');
  return [...pool]..sort((a, b) => rank(a).compareTo(rank(b)));
}

const _enough = 7;

/// The record of the day [key]. The same all day and after a restart, and not
/// again until all of [pool] had its day. Each [step] of "another one" gives a
/// different one.
Dhikr? dailyShare(List<Dhikr> pool, String key, {int step = 0}) {
  if (pool.isEmpty) return null;
  final day = daysBetween('2000-01-01', key);
  return pool[(day + step * _stride(pool.length)) % pool.length];
}

/// A record of the day [key] to send besides [shown], the one of the card: it
/// walks the other way from "another one", and moves on after each of the
/// [sent] shares of the day.
Dhikr? otherShare(
  List<Dhikr> pool,
  String key, {
  required String shown,
  int sent = 0,
}) {
  for (var i = 0; i < pool.length; i++) {
    final dhikr = dailyShare(pool, key, step: -(1 + sent + i));
    if (dhikr != null && dhikr.id != shown) return dhikr;
  }
  return null;
}

/// Far from tomorrow's record, and visits every record before the first again.
int _stride(int length) {
  var stride = length * 2 ~/ 5 + 1;
  while (stride.gcd(length) != 1) {
    stride++;
  }
  return stride;
}

/// The record of [slot] in the week of [date]. Thursday and Friday differ, and
/// none comes back before all of the list was used. Falls back to the daily
/// records, and is null when the content has nothing.
Dhikr? weeklyShare(
  ContentLibrary content,
  ShareSlot slot,
  DateTime date, {
  int step = 0,
}) {
  var pool = [for (final id in weeklyShareIds) ?content.byId(id)];
  if (pool.length < ShareSlot.values.length) pool = dailySharePool(content);
  if (pool.isEmpty) return null;
  // 6 January 2000 was a Thursday, so both days of a week count as one week.
  final week = daysBetween('2000-01-06', dayKey(date)) ~/ 7;
  final index = week * ShareSlot.values.length + slot.index;
  return pool[(index + step) % pool.length];
}

/// When the card of Friday ends without a city.
const _fridayEnd = 18 * 60;

/// The hour from which Thursday's card is the weekly picture.
const _thursdayStart = 17 * 60;

/// The weekly picture that the home screen shows at [now], if any: from
/// Thursday afternoon until the sunset of Friday.
ShareSlot? shareSlotAt(DateTime now, AppSettings settings) {
  final minute = now.hour * 60 + now.minute;
  switch (now.weekday) {
    case DateTime.thursday:
      return minute >= _thursdayStart ? ShareSlot.thursday : null;
    case DateTime.friday:
      final maghrib = settings.prayer?.timesOn(now)[PrayerTime.maghrib];
      // Another day in the far north or with the phone in another zone.
      final end = maghrib != null && dayKey(maghrib) == dayKey(now)
          ? maghrib.hour * 60 + maghrib.minute
          : _fridayEnd;
      return minute < end ? ShareSlot.friday : null;
    default:
      return null;
  }
}
