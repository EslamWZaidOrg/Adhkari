import 'dart:convert';
import 'dart:io';

import 'package:adhkari/core/quran.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../tool/src/quran_bundle.dart';

const _source = 'content/raw/tanzil/quran-uthmani.xml';

void main() {
  final xml = File(_source).readAsStringSync();
  final notice = tanzilNotice(xml);
  final asset = encodeQuran(readTanzil(), notice: notice);
  final quran = decodeQuran(asset);
  final meta = quran.meta!;

  test('the source files are as they were downloaded', () {
    final manifest =
        jsonDecode(File('content/raw/sources.json').readAsStringSync()) as Map;
    final tanzil = [
      for (final s in manifest['sources'] as List)
        if ((s['file'] as String).contains('/tanzil/')) s as Map,
    ];
    expect(tanzil, hasLength(2));
    for (final source in tanzil) {
      final bytes = File(source['file'] as String).readAsBytesSync();
      expect('${sha256.convert(bytes)}', source['sha256']);
    }
  });

  test('has every surah and verse, exactly as the source', () {
    expect(quran.surahs, hasLength(114));
    expect(quran.length, 6236);
    // Read again here, apart from the parser of the app.
    final names = [
      for (final m in RegExp(
        r'<sura index="\d+" name="([^"]*)"',
      ).allMatches(xml))
        m[1],
    ];
    final verses = [
      for (final m in RegExp(
        r'<aya index="\d+" text="([^"]*)"',
      ).allMatches(xml))
        m[1],
    ];
    final bismillah = {
      for (final m in RegExp(
        r'<sura index="(\d+)"[^>]*>\s*<aya [^>]*bismillah="([^"]*)"',
      ).allMatches(xml))
        int.parse(m[1]!): m[2],
    };
    expect([for (final s in quran.surahs) s.name], names);
    expect([for (final s in quran.surahs) ...s.verses], verses);
    for (final surah in quran.surahs) {
      expect(surah.bismillah, bismillah[surah.number], reason: surah.name);
    }
  });

  test('keeps the basmala apart, as the source does', () {
    expect(quran.surah(1).bismillah, isNull);
    expect(quran.surah(9).bismillah, isNull);
    expect(quran.surahs.where((s) => s.bismillah != null), hasLength(112));
    final basmala = quran.verse(const VerseRef(1, 1));
    expect(quran.verse(const VerseRef(2, 1)), isNot(contains(basmala)));
  });

  test('carries the notice of Tanzil with the text', () {
    for (final line in notice.split('\n')) {
      expect(asset, contains(line));
    }
    expect(asset, contains('tanzil.net'));
    expect(asset, contains('CHANGING IT IS NOT ALLOWED'));
  });

  test('counts the verses of each surah as the metadata does', () {
    final data = File('content/raw/tanzil/quran-data.xml').readAsStringSync();
    final suras = RegExp(
      r'<sura index="(\d+)" ayas="(\d+)" start="(\d+)" name="([^"]*)"',
    ).allMatches(data).toList();
    expect(suras, hasLength(114));
    for (final m in suras) {
      final surah = quran.surah(int.parse(m[1]!));
      expect(surah.length, int.parse(m[2]!), reason: surah.name);
      expect(surah.start, int.parse(m[3]!), reason: surah.name);
      expect(surah.name, m[4]);
      expect(surah.latinName, isNotEmpty);
    }
    expect(
      () => withTanzilData(
        parseTanzilText(xml),
        data.replaceFirst('ayas="286"', 'ayas="285"'),
      ),
      throwsFormatException,
    );
  });

  test('has the juz, quarters, pages and sajdas', () {
    expect(meta.juzStarts, hasLength(30));
    expect(meta.quarterStarts, hasLength(240));
    expect(meta.pageStarts, hasLength(604));
    expect(meta.sajdas, hasLength(15));
    for (final starts in [
      meta.juzStarts,
      meta.quarterStarts,
      meta.pageStarts,
    ]) {
      expect(starts.first, const VerseRef(1, 1));
      expect(starts.every(quran.contains), isTrue);
      for (var i = 1; i < starts.length; i++) {
        expect(starts[i] > starts[i - 1], isTrue);
      }
    }
    // The index of a juz shows eight quarters under it.
    for (var juz = 0; juz < 30; juz++) {
      expect(meta.quarterStarts[juz * 8], meta.juzStarts[juz]);
    }
    expect(meta.juzOf(const VerseRef(1, 1)), 1);
    expect(meta.juzOf(const VerseRef(2, 141)), 1);
    expect(meta.juzOf(const VerseRef(2, 142)), 2);
    expect(meta.pageOf(const VerseRef(114, 6)), 604);
    expect(meta.quarterOf(const VerseRef(2, 26)), 2);
  });

  test('reads the text without the metadata', () {
    final bare = decodeQuran(
      encodeQuran(QuranText(parseTanzilText(xml)), notice: notice),
    );
    expect(bare.meta, isNull);
    expect(bare.length, 6236);
    expect(bare.surah(2).latinName, isNull);
  });

  test('orders and numbers the verses', () {
    expect(const VerseRef(2, 5) < const VerseRef(3, 1), isTrue);
    expect(const VerseRef(2, 5) > const VerseRef(2, 4), isTrue);
    expect(quran.indexOf(const VerseRef(1, 1)), 0);
    expect(quran.indexOf(const VerseRef(2, 1)), 7);
    expect(quran.indexOf(const VerseRef(114, 6)), 6235);
    for (var i = 0; i < quran.length; i++) {
      expect(quran.indexOf(quran.refAt(i)), i);
    }
    expect(() => quran.refAt(6236), throwsRangeError);
    expect(quran.contains(const VerseRef(1, 8)), isFalse);
  });

  test('cuts a long surah at the ends of verses, losing nothing', () {
    final surah = quran.surah(2);
    final chunks = chunkVerses(surah, 10, 286);
    expect(chunks.length, greaterThan(10));
    var next = 10;
    for (final (from, to) in chunks) {
      expect(from, next);
      expect(to, greaterThanOrEqualTo(from));
      next = to + 1;
    }
    expect(next, 287);
    expect(chunkVerses(surah, 1, 0), isEmpty);
    expect(chunkVerses(surah, 1, 3, size: 1), [(1, 1), (2, 2), (3, 3)]);
  });
}
