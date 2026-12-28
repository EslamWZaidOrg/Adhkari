/// What may be suggested to the user: in the welcome card, on the home screen
/// and in the dhikr notifications.
library;

import 'package:adhkari/core/arabic_text.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/settings.dart';

/// The longest text that is still read in one go, in letters without marks.
const maxSuggestionLetters = 260;

SuggestionType suggestionTypeOf(Dhikr dhikr) {
  if (dhikr.chapters.contains(Chapter.quranDuas)) {
    return SuggestionType.quranDua;
  }
  if (dhikr.chapters.contains(Chapter.hadiths)) return SuggestionType.hadith;
  if (dhikr.chapters.contains(Chapter.duas)) return SuggestionType.dua;
  return SuggestionType.dhikr;
}

/// Short records of the general sections, without the ones that belong to one
/// situation. The occasion of a verse only says whose supplication it is, so
/// it does not leave a verse out. A text is listed once.
List<Dhikr> suggestionPool(ContentLibrary content) {
  final sections = {
    Chapter.quranDuas,
    Chapter.duas,
    Chapter.istighfar,
    Chapter.dhikr,
    Chapter.hadiths,
    // A section of its own that the content may not have.
    ?Chapter.values.asNameMap()['best'],
  };
  final texts = <String>{};
  return [
    for (final d in content.adhkar)
      if (d.chapters.any(sections.contains) &&
          (d.isQuran || d.occasion == null) &&
          normalizeForSearch(d.text).replaceAll(' ', '').length <=
              maxSuggestionLetters &&
          texts.add(searchIndex(d.text)))
        d,
  ];
}
