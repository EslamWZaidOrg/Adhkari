import 'dart:io';

import 'package:adhkari/app/router.dart';
import 'package:adhkari/core/database.dart';
import 'package:adhkari/core/khatma.dart';
import 'package:adhkari/core/quran.dart';
import 'package:adhkari/core/quran_memo.dart';
import 'package:adhkari/features/memorize/memorize_screen.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';

final _surahs = parseTanzilText(
  File('content/raw/tanzil/quran-uthmani.xml').readAsStringSync(),
);

void main() {
  test('the pieces of every verse are the source again', () {
    final letter = RegExp('[\u0621-\u064a\u0671-\u06d3]');
    for (final surah in _surahs) {
      for (final verse in surah.verses) {
        final pieces = versePieces(verse);
        expect(pieces.join(' '), verse);
        expect(pieces.every(letter.hasMatch), isTrue);
      }
    }
  });

  test('a passage holds ten verses, or a short surah to its end', () {
    final long = _surahs[1];
    expect(memoEnds(long, 5), [for (var i = 5; i <= 14; i++) i]);
    expect(memoEnds(long, long.length), [long.length]);
    expect(offersSurahEnd(long, 1), isFalse);
    // Nineteen verses: all of it from the start, and no second way to its end
    // when the ten reach it.
    final short = _surahs[95];
    expect(short.length, inInclusiveRange(11, shortSurahVerses));
    expect(offersSurahEnd(short, 1), isTrue);
    expect(memoEnds(short, short.length - 9).last, short.length);
    expect(offersSurahEnd(short, short.length - 9), isFalse);
  });

  test('the minutes end at a page, farther for more of them', () {
    final text = KhatmaText.of(testQuran)!;
    var last = 0;
    for (final minutes in [3, 5, 10, 15]) {
      final end = minutesEnd(text, 100, text.length - 1, minutes, 0.6);
      expect(text.pageEnds, contains(end));
      expect(end, greaterThan(last));
      last = end;
    }
    expect(minutesEnd(text, 100, 102, 15, 0.6), 102);
  });

  test('reviews of adhkar and verses, the longest waiting first', () {
    final dhikr = devContent.adhkar.first.id;
    expect(
      dueReviews(
        [
          MemoCard(dhikrId: dhikr, step: 1, dueDay: '2026-03-10'),
          const MemoCard(dhikrId: 'gone', step: 0, dueDay: '2026-03-01'),
        ],
        const [
          QuranMemoCard(
            surah: 112,
            fromAyah: 1,
            toAyah: 4,
            step: 0,
            dueDay: '2026-03-08',
          ),
          QuranMemoCard(
            surah: 113,
            fromAyah: 1,
            toAyah: 5,
            step: 2,
            dueDay: '2026-03-11',
          ),
        ],
        devContent,
        '2026-03-10',
      ),
      [AppRoutes.memorizeVerses(112, 1, 4), AppRoutes.memorizeDhikr(dhikr)],
    );
  });
}
