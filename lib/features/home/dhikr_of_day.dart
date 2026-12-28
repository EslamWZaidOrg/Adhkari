/// Which dhikr the home screen shows today.
library;

import 'package:adhkari/core/arabic_text.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/day_logic.dart';

/// The longest text that still reads at a glance, in letters without marks.
const maxDailyDhikrLetters = 160;

/// A short dhikr of the general sections, the same for the whole of [day]
/// (a day key) and the next one of the list on the next day. Null when the
/// content has none. Verses are left to their own screens.
Dhikr? dhikrOfDay(ContentLibrary content, String day) {
  final candidates = [
    for (final d in content.adhkar)
      if (d.isCounted &&
          !d.isQuran &&
          (d.chapters.contains(Chapter.duas) ||
              d.chapters.contains(Chapter.dhikr)) &&
          normalizeForSearch(d.text).replaceAll(' ', '').length <=
              maxDailyDhikrLetters)
        d,
  ];
  if (candidates.isEmpty) return null;
  return candidates[daysBetween('2000-01-01', day) % candidates.length];
}
