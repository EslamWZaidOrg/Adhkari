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
/// it does not leave a verse out, and the best adhkar are shown together with
/// their occasion. A text is listed once, from the best adhkar if it is there,
/// because those come with their virtue.
List<Dhikr> suggestionPool(ContentLibrary content) {
  final sections = {
    Chapter.quranDuas,
    Chapter.duas,
    Chapter.istighfar,
    Chapter.dhikr,
    Chapter.hadiths,
    Chapter.best,
  };
  bool isBest(Dhikr d) => d.chapters.contains(Chapter.best);
  final chosen = <String, Dhikr>{};
  for (final d in content.adhkar) {
    if (d.chapters.any(sections.contains) &&
        (d.isQuran || d.occasion == null || isBest(d)) &&
        normalizeForSearch(d.text).replaceAll(' ', '').length <=
            maxSuggestionLetters) {
      final text = searchIndex(d.text);
      final other = chosen[text];
      if (other == null || (isBest(d) && !isBest(other))) chosen[text] = d;
    }
  }
  return chosen.values.toList();
}
