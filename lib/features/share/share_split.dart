/// Where a text may be cut into the pages of a series. Nothing here changes a
/// text: the pieces joined together are the text again.
library;

import 'package:adhkari/core/content.dart';

/// Which punctuation may end a page, from the strongest places to all of them.
enum SplitTier { sentence, comma, colon }

const _sentenceEnds = '.!?;؟؛';
const _commas = ',،';
const _colons = ':';

/// What opens a part that must stay whole: brackets, and the braces that hold
/// verses quoted inside a text.
const _openers = '([{﴿';
const _closers = ')]}﴾';

/// Marks that may stand between the punctuation and the space after it.
const _trailing = '"\'»”’';

/// The pieces of [text], cut after a line break of the text, or after a mark of
/// [tier] that a space follows. Never inside brackets or a quoted verse. Each
/// piece keeps the space after it.
List<String> splitPhrases(String text, [SplitTier tier = SplitTier.colon]) {
  final marks = [
    _sentenceEnds,
    if (tier.index >= SplitTier.comma.index) _commas,
    if (tier.index >= SplitTier.colon.index) _colons,
  ].join();
  final space = RegExp(r'\s');
  final pieces = <String>[];
  var start = 0;
  var depth = 0;
  for (var i = 0; i < text.length; i++) {
    final c = text[i];
    if (_openers.contains(c)) depth++;
    if (_closers.contains(c) && depth > 0) depth--;
    if (depth > 0 || !space.hasMatch(c)) continue;
    var end = i + 1;
    while (end < text.length && space.hasMatch(text[end])) {
      end++;
    }
    var before = i - 1;
    while (before >= start && _trailing.contains(text[before])) {
      before--;
    }
    final breaks =
        text.substring(i, end).contains('\n') ||
        (before >= start &&
            (marks.contains(text[before]) || _closesAfterMark(text, before)));
    if (breaks && end < text.length && i > start) {
      pieces.add(text.substring(start, end));
      start = end;
    }
    i = end - 1;
  }
  pieces.add(text.substring(start));
  return pieces;
}

/// A closing bracket right after the end of a sentence.
bool _closesAfterMark(String text, int at) =>
    at > 0 &&
    _closers.contains(text[at]) &&
    _sentenceEnds.contains(text[at - 1]);

/// The pieces of the Arabic text of [dhikr]. Verses are cut only where one
/// ends.
List<String> splitDhikr(Dhikr dhikr, [SplitTier tier = SplitTier.colon]) {
  if (!dhikr.isQuran) return splitPhrases(dhikr.text, tier);
  final lines = dhikr.text.split('\n');
  final pieces = <String>[];
  var piece = StringBuffer();
  for (final (i, line) in lines.indexed) {
    piece.write(line);
    if (i == lines.length - 1) break;
    piece.write('\n');
    if (dhikr.endsVerse(i)) {
      pieces.add(piece.toString());
      piece = StringBuffer();
    }
  }
  return pieces..add(piece.toString());
}
