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

// The Uthmani spelling of the Quran beside what a user types. A letter that
// one of the two spellings leaves out or writes differently becomes a code in
// the text, and the code takes any of its readings.
const _uthmaniReadings = [
  ['ا', ''], // 1: a small or silent alef
  ['و', 'وا', 'ا'], // 2: waw with a small alef, as in the word for prayer
  ['ي', 'ا'], // 3: alef maqsura with a small alef, inside a word
  ['ي', 'و', 'ا', ''], // 4: a hamza on its own or on a tatweel
  ['و', ''], // 5: a small or silent waw
  ['ي', ''], // 6: a small or silent yeh
  ['ن', ''], // 7: a small noon
  ['ل', 'لل'], // 8: one lam with a shadda for two
];

const _vowels =
    '[\u064B-\u0652\u0653\u06D6-\u06DE\u06E2-\u06E4'
    '\u06E9-\u06ED]*';

final _uthmaniRules = <(RegExp, String)>[
  // Silent letters carry a small circle or rectangle.
  (RegExp('ا$_vowels[\u06DF\u06E0]'), '\u0001'),
  (RegExp('و$_vowels[\u06DF\u06E0]'), '\u0005'),
  (RegExp('[يى]$_vowels[\u06DF\u06E0]'), '\u0006'),
  (RegExp('\u0640$_vowels\u0654$_vowels'), '\u0004'),
  (RegExp('\u0621'), '\u0004'),
  (RegExp('\u0671\u0644(?=\u0651|$_vowels\u0651)'), 'ا\u0008'),
  (RegExp('و$_vowels\u0670'), '\u0002'),
  // At the end of a word it is read as typed, a yeh.
  (RegExp('ى$_vowels\u0670(?=$_vowels(\$| |\n))'), 'ي'),
  (RegExp('ى$_vowels\u0670'), '\u0003'),
  (RegExp('\u0670'), '\u0001'),
  (RegExp('\u06E5'), '\u0005'),
  (RegExp('[\u06E6\u06E7]'), '\u0006'),
  (RegExp('\u06E8'), '\u0007'),
];

final _notUthmani = RegExp(r'[^\u0001-\u0008\u0621-\u064A \n]');

/// A verse in Uthmani spelling, ready for [uthmaniContains].
String foldUthmani(String verse) => foldUthmaniLines([verse]).first;

/// [foldUthmani] of each verse, all at once, which is several times quicker.
List<String> foldUthmaniLines(List<String> verses) {
  var text = verses.join('\n');
  for (final (pattern, code) in _uthmaniRules) {
    text = text.replaceAll(pattern, code);
  }
  return text
      .replaceAll(_marks, '')
      .replaceAll(RegExp('[أإآٱ]'), 'ا')
      .replaceAll('ؤ', 'و')
      .replaceAll(RegExp('[ئى]'), 'ي')
      .replaceAll('ة', 'ه')
      .replaceAll(_notUthmani, '')
      .replaceAll(RegExp(' +'), ' ')
      .split('\n')
      .map((line) => line.trim())
      .toList();
}

/// Whether [query], as [normalizeForSearch] gives it, is in [folded]. A space
/// of the query may be missing from the text, which joins some words.
bool uthmaniContains(String folded, String query) {
  if (query.isEmpty) return false;
  for (var start = 0; start < folded.length; start++) {
    if (_matches(folded, start, query, 0)) return true;
  }
  return false;
}

bool _matches(String text, int i, String query, int j) {
  while (j < query.length) {
    final c = i < text.length ? text.codeUnitAt(i) : -1;
    if (c >= 1 && c <= _uthmaniReadings.length) {
      for (final reading in _uthmaniReadings[c - 1]) {
        // The query may end inside a reading of two letters.
        var k = 0;
        while (k < reading.length &&
            j + k < query.length &&
            reading.codeUnitAt(k) == query.codeUnitAt(j + k)) {
          k++;
        }
        if (k == reading.length || j + k == query.length) {
          if (_matches(text, i + 1, query, j + k)) return true;
        }
      }
      return false;
    }
    if (c == query.codeUnitAt(j)) {
      i++;
    } else if (query.codeUnitAt(j) != 0x20) {
      return false;
    }
    j++;
  }
  return true;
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
