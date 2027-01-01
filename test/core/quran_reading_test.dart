import 'dart:io';

import 'package:adhkari/core/quran.dart';
import 'package:adhkari/core/quran_reading.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final quran = decodeQuran(File(quranAsset).readAsStringSync());
  final start = DateTime(2026, 3, 10, 8);
  DateTime at(int seconds) => start.add(Duration(seconds: seconds));
  // 100 letters a verse: four seconds each.
  ReadingMeter meter() => ReadingMeter((_) => 100);

  test('a verse takes time by its length', () {
    expect(wasRead(100, const Duration(seconds: 4)), isTrue);
    expect(wasRead(100, const Duration(milliseconds: 3999)), isFalse);
    expect(wasRead(0, Duration.zero), isTrue);
    expect(lettersOf(quran.verse(const VerseRef(2, 282))), greaterThan(400));
    expect(lettersOf('ab c'), lessThan(4));
  });

  test('counts what was passed, if it stayed long enough', () {
    final read = meter();
    expect(read.show(0, 9, at(0)), isNull);
    expect(read.show(10, 19, at(40)), (0, 9));
    // Flipped past.
    expect(read.show(20, 29, at(41)), isNull);
    expect(read.show(30, 39, at(42)), isNull);
    // Scrolled on by half a screen: only what left it.
    expect(read.show(35, 44, at(62)), (30, 34));
    // The same top is the same stay.
    expect(read.show(35, 49, at(70)), isNull);
    expect(read.leave(at(122)), (35, 49));
    expect(read.leave(at(200)), isNull);
  });

  test('going back or jumping counts nothing that was not read', () {
    final read = meter()..show(50, 59, at(0));
    expect(read.show(40, 49, at(100)), isNull);
    expect(read.show(500, 509, at(200)), isNull);
    read.reset();
    expect(read.show(510, 519, at(300)), isNull);
  });

  test('the time away is not reading time', () {
    final read = meter()
      ..show(0, 9, at(0))
      ..pause(at(2))
      ..resume(at(1000));
    expect(read.show(10, 19, at(1003)), isNull);
    read
      ..pause(at(1004))
      ..resume(at(2000));
    expect(read.leave(at(2039)), (10, 19));
  });

  test('fits a page by the size of its text, down to a minimum', () {
    double height(double size) => size * 20;
    ({double size, bool fits}) fit(double room, {bool shrink = true}) =>
        pageSize(
          wanted: 28,
          minimum: 20,
          room: room,
          shrink: shrink,
          height: height,
        );
    expect(fit(600), (size: 28, fits: true));
    expect(fit(500), (size: 25, fits: true));
    expect(fit(400), (size: 20, fits: true));
    // Too much for the screen: the reader's size, and it scrolls.
    expect(fit(399), (size: 28, fits: false));
    expect(fit(500, shrink: false), (size: 28, fits: false));
  });

  test('the pages hold every verse once, cut at surahs', () {
    var next = 0;
    for (var page = 1; page <= quran.meta!.pageStarts.length; page++) {
      for (final run in quran.runsOfPage(page)) {
        expect(quran.indexOf(VerseRef(run.surah, run.from)), next);
        next = quran.indexOf(VerseRef(run.surah, run.to)) + 1;
        expect(quran.meta!.pageOf(VerseRef(run.surah, run.to)), page);
      }
    }
    expect(next, quran.length);
    expect(quran.runsOfPage(604).map((r) => r.surah), [112, 113, 114]);
  });
}
