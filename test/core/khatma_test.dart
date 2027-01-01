import 'dart:io';

import 'package:adhkari/core/database.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/hijri.dart';
import 'package:adhkari/core/khatma.dart';
import 'package:adhkari/core/quran.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart' show memoryDatabase;

final _quran = decodeQuran(File(quranAsset).readAsStringSync());
final _text = KhatmaText.of(_quran)!;
const _today = '2027-03-10';

Khatma _khatma({
  String start = _today,
  String? end,
  int? minutes,
  int from = 0,
  int? to,
  int? reached,
  String? paused,
}) => Khatma(
  id: 1,
  name: '',
  startDay: start,
  endDay: end,
  minutesPerDay: minutes,
  fromIndex: from,
  toIndex: to ?? _quran.length - 1,
  reachedIndex: reached,
  shared: false,
  pausedDay: paused,
);

KhatmaPart? _part(Khatma k, [String day = _today]) =>
    todayPart(_text, k, day: day, secondsPerWord: 0.6);

/// Reads the part of each day until the end, and returns the pages of each.
List<double> _readThrough(Khatma k, {Set<int> missed = const {}}) {
  final pages = <double>[];
  var day = k.startDay;
  for (var i = 0; !k.finished; i++) {
    expect(i, lessThan(1000));
    if (!missed.contains(i)) {
      final part = _part(k, day)!;
      expect(part.from, k.next);
      expect(_text.pageEnds.contains(part.to) || part.to == k.toIndex, isTrue);
      pages.add(_text.pages(part.from, part.to));
      k = markedUpTo(k, part.to, day);
    }
    day = addDays(day, 1);
  }
  return pages;
}

void main() {
  test('the pages cover the text without gaps', () {
    expect(_text.pageEnds.length, 604);
    expect(_text.pageEnds.last, _quran.length - 1);
    expect(_text.pageOf(0), 1);
    expect(_text.pageOf(_quran.length - 1), 604);
    expect(_text.pages(0, _quran.length - 1), closeTo(604, 1e-6));
    for (var page = 1; page <= 604; page++) {
      expect(
        _text.firstOfPage(page),
        lessThanOrEqualTo(_text.lastOfPage(page)),
      );
      expect(_text.pageOf(_text.firstOfPage(page)), page);
      expect(_text.pageOf(_text.lastOfPage(page)), page);
    }
  });

  test('thirty days read the whole text in even parts', () {
    final pages = _readThrough(_khatma(end: addDays(_today, 29)));
    expect(pages.length, 30);
    for (final day in pages) {
      expect(day, inInclusiveRange(19, 22));
    }
    expect(pages.fold(0.0, (a, b) => a + b), closeTo(604, 1e-6));
  });

  test('a missed day spreads over the days left', () {
    final pages = _readThrough(
      _khatma(end: addDays(_today, 29)),
      missed: {3, 4, 5},
    );
    expect(pages.length, 27);
    expect(pages.reduce((a, b) => a > b ? a : b), lessThanOrEqualTo(25));
  });

  test('more days than pages still ends, a page at a time', () {
    final pages = _readThrough(
      _khatma(end: addDays(_today, 59), to: _text.lastOfPage(20)),
    );
    expect(pages.length, 20);
  });

  test('a part stays the same while it is read, and then is done', () {
    var k = _khatma(end: addDays(_today, 29));
    final first = _part(k)!;
    expect(first.from, 0);
    expect(first.done, isFalse);
    k = khatmaAfterReading(k, 0, 10, _today)!;
    final again = _part(k)!;
    expect((again.from, again.to), (first.from, first.to));
    k = khatmaAfterReading(k, 11, first.to, _today)!;
    expect(_part(k)!.done, isTrue);
    // The next day starts after it.
    expect(_part(k, addDays(_today, 1))!.from, first.to + 1);
  });

  test('only a reading that goes on from the place moves it', () {
    final k = _khatma(reached: 100, minutes: 10);
    expect(khatmaAfterReading(k, 200, 300, _today), isNull);
    expect(khatmaAfterReading(k, 10, 100, _today), isNull);
    expect(khatmaAfterReading(k, 101, 120, _today)!.reachedIndex, 120);
    expect(khatmaAfterReading(k, 50, 150, _today)!.reachedIndex, 150);
  });

  test('marking back takes a mistake away', () {
    var k = markedUpTo(_khatma(minutes: 10), 500, _today);
    k = markedUpTo(k, 20, _today);
    expect(k.reachedIndex, 20);
    expect(_part(k)!.from, 0);
    k = markedUpTo(k, -1, _today);
    expect(k.reachedIndex, isNull);
  });

  test('the end is marked, and a finished one has no part', () {
    final k = markedUpTo(_khatma(minutes: 10), 99999, _today);
    expect(k.finished, isTrue);
    expect(k.finishedAt, parseDayKey(_today));
    expect(k.fraction, 1);
    expect(_part(k, addDays(_today, 1)), isNull);
  });

  test('past the chosen day the pace of the plan is kept', () {
    final k = _khatma(end: addDays(_today, 29));
    final late = _part(k, addDays(_today, 40))!;
    expect(_text.pages(late.from, late.to), inInclusiveRange(19, 22));
  });

  test('on the last day everything is left', () {
    final k = _khatma(end: _today);
    expect(_part(k)!.to, _quran.length - 1);
  });

  test('a plan that starts later is upcoming', () {
    final k = _khatma(start: addDays(_today, 5), end: addDays(_today, 34));
    final part = _part(k)!;
    expect(part.upcoming, isTrue);
    expect(_text.pages(part.from, part.to), inInclusiveRange(19, 22));
  });

  test('minutes a day follow the length of the text and the pace', () {
    final k = _khatma(minutes: 10);
    final part = _part(k)!;
    final words = _text.words(part.from, part.to);
    // Ten minutes at three quarters of a second a word.
    expect(words, inInclusiveRange(600, 1000));
    final slower = todayPart(_text, k, day: _today, secondsPerWord: 1.2)!;
    expect(slower.to, lessThan(part.to));
    final days = daysForMinutes(_text, 0, _quran.length - 1, 10, 0.6);
    expect(days, inInclusiveRange(80, 120));
  });

  test('a pause has no part, and moves the end by its days', () {
    final k = pausedKhatma(_khatma(end: addDays(_today, 29)), _today);
    expect(_part(k), isNull);
    final back = resumedKhatma(k, addDays(_today, 7));
    expect(back.paused, isFalse);
    expect(back.endDay, addDays(_today, 36));
    expect(resumedKhatma(back, _today), back);
  });

  test('Ramadan is offered from two weeks before to its end', () {
    String? dayOf(int month, int day) {
      for (var i = 0; i < 400; i++) {
        final key = addDays('2027-01-01', i);
        final h = hijriDateOf(parseDayKey(key));
        if (h.month == month && h.day == day) return key;
      }
      return null;
    }

    expect(ramadanPlan(dayOf(8, 10)!), isNull);
    expect(ramadanPlan(dayOf(10, 2)!), isNull);
    final before = ramadanPlan(dayOf(8, 20)!)!;
    expect(before.start, dayOf(9, 1));
    expect(daysBetween(before.start, before.end) + 1, inInclusiveRange(29, 30));
    final within = dayOf(9, 10)!;
    expect(ramadanPlan(within), (start: within, end: before.end));
  });

  test('what is read is added to the day and moves the khatma', () async {
    final db = memoryDatabase();
    addTearDown(db.close);
    await db.addKhatma(
      KhatmasCompanion.insert(
        name: '',
        startDay: _today,
        fromIndex: 0,
        toIndex: 6235,
      ),
    );
    await db.addQuranReading(_today, 0, 6);
    await db.addQuranReading(_today, 2000, 2010);
    final khatma = (await db.allKhatmas()).single;
    expect(khatma.reachedIndex, 6);
    expect(khatma.progressDay, _today);
    expect(khatma.dayStart, 0);
  });
}
