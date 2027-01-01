/// Search in the Quran.
library;

import 'package:adhkari/core/arabic_text.dart';
import 'package:adhkari/core/quran.dart';

/// What a query finds.
class QuranFound {
  const QuranFound({this.goTo, this.surahs = const [], this.verses = const []});

  /// The verse that a query such as "2:255" names.
  final VerseRef? goTo;

  /// Surahs found by their name or number.
  final List<Surah> surahs;

  /// Verses that have the words, in the order of the mushaf.
  final List<VerseRef> verses;

  bool get isEmpty => goTo == null && surahs.isEmpty && verses.isEmpty;
}

final _reference = RegExp(r'^\s*([0-9٠-٩]+)\s*[:：]\s*([0-9٠-٩]+)\s*$');

/// The place named by "surah:verse", in either style of digits.
VerseRef? parseVerseRef(String query) {
  final match = _reference.firstMatch(query);
  if (match == null) return null;
  return VerseRef(parseNumber(match[1]!)!, parseNumber(match[2]!)!);
}

class QuranSearch {
  /// [folded] is the verses as [foldUthmaniLines] gives them, which the app
  /// bundles. Without it they are folded here, which takes a moment.
  QuranSearch(this.quran, {List<String>? folded})
    : _verses =
          folded ??
          foldUthmaniLines([for (final surah in quran.surahs) ...surah.verses]),
      _names = [
        for (final surah in quran.surahs)
          (
            normalizeForSearch(surah.name),
            _plain(normalizeForSearch(surah.latinName ?? '')),
          ),
      ];

  final QuranText quran;
  final List<String> _verses;
  final List<(String, String)> _names;

  /// Latin names are typed without their hyphens and apostrophes.
  static String _plain(String text) => text.replaceAll(' ', '');

  /// Surahs whose name has [query], or whose number it is.
  List<Surah> surahs(String query) {
    final number = parseNumber(query);
    if (number != null) {
      return [if (number >= 1 && number <= surahCount) quran.surah(number)];
    }
    var wanted = normalizeForSearch(query);
    // "Surah" before the name is how people say it.
    wanted = wanted.replaceFirst(RegExp(r'^(سوره|surah|sura) '), '');
    if (wanted.isEmpty) return const [];
    final latin = _plain(wanted);
    return [
      for (final (i, (name, latinName)) in _names.indexed)
        if (name.contains(wanted) || latinName.contains(latin)) quran.surahs[i],
    ];
  }

  QuranFound find(String query) {
    final ref = parseVerseRef(query);
    if (ref != null) {
      return QuranFound(goTo: quran.contains(ref) ? ref : null);
    }
    final wanted = normalizeForSearch(query);
    // A single letter is in nearly every verse.
    final words = wanted.length < 2 || parseNumber(query) != null;
    return QuranFound(
      surahs: surahs(query),
      verses: words
          ? const []
          : [
              for (final (i, verse) in _verses.indexed)
                if (uthmaniContains(verse, wanted)) quran.refAt(i),
            ],
    );
  }
}
