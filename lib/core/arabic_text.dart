/// Helpers for searching and measuring Arabic text. None of them changes the
/// text that is shown to the user.
library;

final _marks = RegExp(
  '[\u0610-\u061A\u0640\u064B-\u065F\u06D6-\u06ED\u200B-\u200F]',
);
final _notLetterOrSpace = RegExp(r'[^\u0621-\u064A\u0671\u0660-\u0669\w ]');
final _hasLetter = RegExp('[\u0621-\u064A\u0671]');

String _unify(String text) => text
    .replaceAll(RegExp('[أإآٱ]'), 'ا')
    .replaceAll('ؤ', 'و')
    .replaceAll(RegExp('[ئى]'), 'ي')
    .replaceAll('ة', 'ه')
    .replaceAll('ء', '')
    .replaceAll(_notLetterOrSpace, ' ')
    .replaceAll(RegExp(' +'), ' ')
    .trim();

/// Letters of the Latin names and transliterations in the app's data.
const _latin = {
  'a': 'àáâãäåāăą', 'c': 'çćč', 'd': 'ďđḍ', 'e': 'èéêëēėęě', 'g': 'ğģ', //
  'h': 'ḥ', 'i': 'ìíîïīįı', 'k': 'ķ', 'l': 'ļľł', 'n': 'ñńņňṉ',
  'o': 'òóôõöøōő', 'r': 'řṟ', 's': 'śşšșṣ', 't': 'ţťțṭ',
  'u': 'ùúûüūůűų', 'y': 'ýÿ', 'z': 'źżžẓ',
};
final _latinBase = {
  for (final MapEntry(key: base, value: letters) in _latin.entries)
    for (final letter in letters.split('')) letter: base,
};

String _foldLatin(String text) => text
    .toLowerCase()
    .replaceAll('\u0307', '')
    .split('')
    .map((c) => _latinBase[c] ?? c)
    .join();

/// Ignores diacritics, hamza forms, ta marbuta, alef maqsura and letter case.
String normalizeForSearch(String text) => _unify(
  _foldLatin(text)
      .replaceAll('\n', ' ')
      .replaceAll(_marks, '')
      .replaceAll('\u0670', ''),
);

/// Search index of a text. Uthmani spelling writes some long vowels as a small
/// alef, so both readings are indexed.
String searchIndex(String text) {
  final flat = text.replaceAll('\n', ' ').replaceAll(_marks, '');
  return '${_unify(flat.replaceAll('\u0670', ''))}\n'
      '${_unify(flat.replaceAll('\u0670', 'ا'))}';
}

/// Whether [text] starts with an Arabic letter, whatever the app's language is.
bool isArabic(String text) {
  final letter = RegExp('[A-Za-z\u0621-\u064A\u0671]').firstMatch(text)?[0];
  return letter == null || letter.codeUnitAt(0) > 0x600;
}

/// Splits on spaces and keeps stand-alone marks, such as Quranic pause signs,
/// with the word before them.
List<String> splitWords(String text) {
  final words = <String>[];
  for (final part in text.split(RegExp(r'\s+'))) {
    if (part.isEmpty) continue;
    if (words.isNotEmpty && !_hasLetter.hasMatch(part)) {
      words.last = '${words.last} $part';
    } else {
      words.add(part);
    }
  }
  return words;
}

String formatNumber(int number, {required bool eastern}) {
  final text = '$number';
  if (!eastern) return text;
  return String.fromCharCodes(
    text.codeUnits.map((c) => c >= 0x30 && c <= 0x39 ? c - 0x30 + 0x660 : c),
  );
}

/// Reads a number written with either digit style.
int? parseNumber(String text) => int.tryParse(
  String.fromCharCodes(
    text.trim().codeUnits.map(
      (c) => c >= 0x660 && c <= 0x669 ? c - 0x660 + 0x30 : c,
    ),
  ),
);
