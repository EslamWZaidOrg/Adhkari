/// The rules of memorizing verses. Pure, so that they can be tested.
library;

import 'package:adhkari/core/quran.dart';

/// How many verses one passage holds at most, unless it runs to the end of a
/// short surah.
const maxMemoVerses = 10;

/// A surah this short can be taken to its end from any of its verses.
const shortSurahVerses = 20;

final _letter = RegExp('[\u0621-\u064a\u0671-\u06d3]');

/// The words of [verse], cut only at its spaces. A pause or prostration mark
/// stands alone in the source: it stays with the word before it, which a mark
/// cannot be shown without. Joined with spaces, this is [verse] again.
List<String> versePieces(String verse) {
  final pieces = <String>[];
  for (final token in verse.split(' ')) {
    if (pieces.isEmpty || _letter.hasMatch(token)) {
      pieces.add(token);
    } else {
      pieces.last = '${pieces.last} $token';
    }
  }
  return pieces;
}

/// The last verses a passage that starts at [from] can have.
List<int> memoEnds(Surah surah, int from) => [
  for (var to = from; to <= surah.length && to < from + maxMemoVerses; to++) to,
];

/// Whether [from] to the end of [surah] is offered beside [memoEnds].
bool offersSurahEnd(Surah surah, int from) =>
    surah.length <= shortSurahVerses && surah.length - from >= maxMemoVerses;
