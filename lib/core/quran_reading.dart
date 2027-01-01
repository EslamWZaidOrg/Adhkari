/// The rules of reading the Quran that need no screen: what counts as read and
/// the text size that a page fits in.
library;

/// The least time in which a letter can be read. A page of the mushaf has about
/// 500, so it needs some 20 seconds.
const timePerLetter = Duration(milliseconds: 40);

final _letter = RegExp('[\u0621-\u063A\u0641-\u064A\u0671]');

/// The letters of [verse], without its marks.
int lettersOf(String verse) => _letter.allMatches(verse).length;

/// Whether verses of [letters] letters that were on the screen for [shown]
/// could have been read.
bool wasRead(int letters, Duration shown) => shown >= timePerLetter * letters;

/// Follows what is on the screen and says what was read. The reader writes what
/// it says through AppDatabase.addQuranReading, and nothing else: one row a day
/// in QuranReadingDays, whose verses add up every reading. The one rule: verses
/// that the reading moves past count when they were on the screen long enough
/// to be read, by their length. Flipping through counts nothing, and neither
/// does a jump. Verses are counted from 0 over the whole text
/// (QuranText.indexOf) and ranges include both ends.
class ReadingMeter {
  ReadingMeter(this.letters);

  /// The letters of the verse at an index.
  final int Function(int index) letters;

  (int, int)? _range;
  DateTime? _since;

  /// Time on the screen before a pause.
  Duration _before = Duration.zero;

  /// The screen now shows [first] to [last]. Gives the verses that were read
  /// on the way here, or null.
  (int, int)? show(int first, int last, DateTime now) {
    final old = _range;
    (int, int)? read;
    if (old != null) {
      if (old.$1 == first) {
        _range = (first, last);
        return null;
      }
      // Forwards, to verses that were on the screen or right after it.
      if (first > old.$1 && first <= old.$2 + 1) {
        read = _counted(old.$1, first - 1, now);
      }
    }
    _range = (first, last);
    _before = Duration.zero;
    _since = now;
    return read;
  }

  /// The reader is left: what is on the screen counts if it was there long
  /// enough.
  (int, int)? leave(DateTime now) {
    final range = _range;
    final read = range == null ? null : _counted(range.$1, range.$2, now);
    reset();
    return read;
  }

  /// The screen is hidden, and time stops until [resume].
  void pause(DateTime now) {
    if (_since case final since?) _before += now.difference(since);
    _since = null;
  }

  void resume(DateTime now) => _since ??= now;

  /// Forgets what is on the screen: after a jump, or while only listening.
  void reset() {
    _range = null;
    _since = null;
    _before = Duration.zero;
  }

  (int, int)? _counted(int from, int to, DateTime now) {
    var shown = _before;
    if (_since case final since?) shown += now.difference(since);
    var count = 0;
    for (var i = from; i <= to; i++) {
      count += letters(i);
    }
    return wasRead(count, shown) ? (from, to) : null;
  }
}

/// The size a page is set in. A page fits the screen by shrinking from
/// [wanted] down to [minimum], and scrolls when even that does not fit, or when
/// [shrink] says that the reader asked for a large text.
///
/// [height] gives the height of the page at a size.
({double size, bool fits}) pageSize({
  required double wanted,
  required double minimum,
  required double room,
  required bool shrink,
  required double Function(double size) height,
}) {
  if (height(wanted) <= room) return (size: wanted, fits: true);
  if (shrink && wanted > minimum) {
    // Whole steps between the two, the largest that fits.
    var low = minimum.ceil();
    var high = wanted.ceil() - 1;
    int? best;
    while (low <= high) {
      final middle = (low + high) >> 1;
      if (height(middle.toDouble()) <= room) {
        best = middle;
        low = middle + 1;
      } else {
        high = middle - 1;
      }
    }
    if (best != null) return (size: best.toDouble(), fits: true);
  }
  return (size: wanted, fits: false);
}
