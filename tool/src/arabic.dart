/// Text comparison helpers. They are used only to compare texts, never to
/// produce text that is shown to the user.
library;

final _marks = RegExp('[\u0610-\u061A\u0640\u064B-\u065F\u0670\u06D6-\u06ED]');
final _nonLetters = RegExp('[^\u0621-\u064A\u0671]+');
final _harakat = RegExp('[\u064B-\u0652\u0670]');

/// Words without diacritics, with hamza, alef maqsura and ta marbuta unified.
List<String> normalizedWords(String text) => text
    .replaceAll(_marks, '')
    .replaceAll(RegExp('[أإآٱ]'), 'ا')
    .replaceAll('ى', 'ي')
    .replaceAll('ة', 'ه')
    .split(_nonLetters)
    .where((word) => word.isNotEmpty)
    .toList();

/// Consonants only. Uthmani and modern spelling differ mostly in long vowels
/// and hamza seats, so equal skeletons mean the same verse.
String consonantSkeleton(String text) =>
    normalizedWords(text).join().replaceAll(RegExp('[اويءؤئ]'), '');

/// Words of two letters or more that carry no diacritics at all.
int countBareWords(String text) => text
    .split(RegExp(r'\s+'))
    .where((w) => normalizedWords(w).join().length > 1 && !_harakat.hasMatch(w))
    .length;

/// Share of the four-word runs of [needle] that also appear in [haystack].
double phraseOverlap(String needle, String haystack) {
  final words = normalizedWords(needle);
  if (words.isEmpty) return 0;
  final target = ' ${normalizedWords(haystack).join(' ')} ';
  final size = words.length < 4 ? words.length : 4;
  final runs = [
    for (var i = 0; i + size <= words.length; i++)
      words.sublist(i, i + size).join(' '),
  ];
  return runs.where((run) => target.contains(' $run ')).length / runs.length;
}
