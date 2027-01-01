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

/// What the daily picture offers: chosen by hand as good to send to anyone at
/// any time, with no occasion of its own. Remembrance is the largest share,
/// then short hadiths, supplications and verses. Ids only, as above. To be
/// gone over by the reviewer with the rest of the content.
const dailyShareIds = [
  // Remembrance.
  'hadith-6211',
  'hadith-5516',
  'hadith-5507',
  'hadith-5508',
  'hadith-4201',
  'hadith-6112',
  'hadith-3567',
  'hadith-5477',
  'hadith-65905',
  'hadith-10915-1',
  'hadith-65158',
  'hadith-65906',
  'hadith-65925',
  'hadith-4817',
  'hadith-65923',
  'morning-evening-004',
  // Short hadiths.
  'hadith-5509',
  'hadith-5913',
  'hadith-4716',
  'hadith-4177',
  'hadith-4717',
  'hadith-5348',
  'hadith-3017',
  'hadith-66255',
  'hadith-5866',
  'hadith-4302',
  // Supplications.
  'hadith-5502',
  'hadith-3057',
  'hadith-3142',
  'hadith-5915',
  'hadith-65910',
  'hadith-5482',
  'hadith-6331',
  // Verses.
  'quran-20-25',
  'quran-20-114',
  'quran-18-10',
  'quran-27-19',
  'quran-17-24',
  'quran-3-173',
  'quran-21-87',
];

/// The longest text that still makes a large, airy picture, in letters without
/// marks. A test checks every record of the pool with the sizes of a Status.
const maxPictureLetters = 220;

/// Why a record is not offered to be posted. What is posted is read by people
/// who never asked for it: it must be checked, short, whole, sourced and
/// understood with nothing around it.
enum PostingProblem {
  /// A reviewer has not approved it yet.
  unreviewed,

  /// Nobody is named as having recorded it.
  noSource,

  /// Too long for a picture that is read at a glance.
  tooLong,

  /// The words of a narrator sit in the middle of the text.
  aside,

  /// It speaks of doing something a number of times.
  count,

  /// It is easily misread without its explanation.
  needsExplanation,
}

/// Chosen by hand, to be gone over by the reviewer: one forbids making a grave
/// a festival, the other speaks of touching the pebbles during the sermon.
const _needsExplanation = {'hadith-3350', 'hadith-5433'};

final _vowels = RegExp('[\u064B-\u065F\u0670]');
final _aside = RegExp('[-\u2013\u2014]|أو قال');
final _times = RegExp(
  '(?<![\u0621-\u064A])(مرة|مرات|مرتين)(?![\u0621-\u064A])',
);

/// What keeps [d] from being offered to be posted, or null when nothing does.
PostingProblem? postingProblem(Dhikr d) {
  if (!d.reviewed) return PostingProblem.unreviewed;
  if (!d.isQuran && (d.source ?? '').trim().isEmpty) {
    return PostingProblem.noSource;
  }
  if (!_fitsPicture(d)) return PostingProblem.tooLong;
  final plain = d.text.replaceAll(_vowels, '');
  if (_aside.hasMatch(plain)) return PostingProblem.aside;
  if (_times.hasMatch(plain)) return PostingProblem.count;
  if (_needsExplanation.contains(d.id)) return PostingProblem.needsExplanation;
  return null;
}

/// The records of [ids] that the build has and that may be posted.
List<Dhikr> _postable(ContentLibrary content, List<String> ids) => [
  for (final id in ids)
    if (content.byId(id) case final d? when postingProblem(d) == null) d,
];

/// What the daily picture is chosen from: [dailyShareIds] as far as the build
/// has them and they may be posted. A build with too few of them falls back to
/// the records of the general sections that may be posted.
List<Dhikr> dailySharePool(ContentLibrary content) {
  final chosen = _postable(content, dailyShareIds);
  final pool = chosen.length >= _enough ? chosen : _generalPool(content);
  int rank(Dhikr d) => stableHash('share:${d.id}');
  return [...pool]..sort((a, b) => rank(a).compareTo(rank(b)));
}

bool _fitsPicture(Dhikr d) =>
    normalizeForSearch(d.text).replaceAll(' ', '').length <= maxPictureLetters;

/// With their grade or from the Quran while there are enough, and without the
/// weekly ones, so that no two days in a row are alike.
List<Dhikr> _generalPool(ContentLibrary content) {
  final all = suggestionPool(content);
  var short = [
    for (final d in all)
      if (postingProblem(d) == null) d,
  ];
  // With nothing at all that may be posted, which no real build is, the card
  // and the welcome still show something: better a long one than none.
  if (short.isEmpty) short = all.where(_fitsPicture).toList();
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
  return others.length >= _enough ? others : good;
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
  var pool = _postable(content, weeklyShareIds);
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
