import 'package:adhkari/core/arabic_text.dart';
import 'package:adhkari/core/quran.dart';
import 'package:adhkari/core/quran_search.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../tool/src/quran_bundle.dart';

/// Single words as people type them, each with a verse that writes it in the
/// Uthmani way. The verses themselves come from the source file.
const _typed = {
  'العالمين': '1:2',
  'الرحمن': '1:3',
  'الكتاب': '2:2',
  'الصلاة': '2:3',
  'الصلوة': '2:3',
  'الآخرة': '2:4',
  'أولئك': '2:5',
  'آمنوا': '2:9',
  'يا أيها': '2:21',
  'ياأيها': '2:21',
  'الملائكة': '2:31',
  'السماوات': '2:33',
  'إسرائيل': '2:40',
  'الزكاة': '2:43',
  'شيئا': '2:48',
  'موسى': '2:51',
  'الحياة': '2:85',
  'إبراهيم': '2:124',
  'رؤوف': '2:143',
  'الليل': '2:164',
  'القرآن': '2:185',
  'يسألونك': '2:189',
  'داود': '2:251',
  'هداهم': '2:272',
  'الربا': '2:275',
  'الأفئدة': '16:78',
  'مسؤولا': '17:34',
  'ننجي': '21:88',
  'أغنى': '111:2',
};

void main() {
  late QuranText quran;
  late QuranSearch search;

  setUpAll(() {
    final asset = encodeQuran(readTanzil(), notice: 'notice');
    var watch = Stopwatch()..start();
    quran = decodeQuran(asset);
    final decode = watch.elapsedMilliseconds;
    watch = Stopwatch()..start();
    search = QuranSearch(quran);
    final fold = watch.elapsedMilliseconds;
    printOnFailure('decode $decode ms, fold $fold ms');
    // ignore: avoid_print
    print('Quran: decode $decode ms, fold $fold ms, ${asset.length} chars');
  });

  test('finds typed words in the Uthmani spelling', () {
    final missed = <String>[];
    for (final MapEntry(key: word, value: where) in _typed.entries) {
      if (!search.find(word).verses.contains(parseVerseRef(where))) {
        missed.add('$word $where');
      }
    }
    expect(missed, isEmpty);
  });

  test('ignores the marks of what is typed', () {
    expect(search.find('الرَّحْمَنِ').verses, search.find('الرحمن').verses);
  });

  test('every verse is found by its own text, as pasted', () {
    final missed = [
      for (var i = 0; i < quran.length; i++)
        if (!uthmaniContains(
          foldUthmani(quran.verse(quran.refAt(i))),
          normalizeForSearch(quran.verse(quran.refAt(i))),
        ))
          '${quran.refAt(i)}',
    ];
    expect(missed, isEmpty);
  });

  test('is quick enough to search while typing', () {
    final watch = Stopwatch()..start();
    var runs = 0;
    for (final word in _typed.keys) {
      search.find(word);
      runs++;
    }
    final each = watch.elapsedMicroseconds / runs / 1000;
    // ignore: avoid_print
    print('Quran: ${each.toStringAsFixed(1)} ms a query');
    expect(each, lessThan(250));
  });

  test('goes to a verse named by its numbers', () {
    expect(search.find('2:255').goTo, const VerseRef(2, 255));
    expect(search.find('٢ : ٢٥٥').goTo, const VerseRef(2, 255));
    expect(search.find('2:255').verses, isEmpty);
    expect(search.find('2:300').isEmpty, isTrue);
    expect(search.find('115:1').isEmpty, isTrue);
  });

  test('finds a surah by its name or number', () {
    List<int> surahs(String q) => [for (final s in search.surahs(q)) s.number];
    expect(surahs('البقرة'), [2]);
    expect(surahs('بقره'), [2]);
    expect(surahs('سورة الكهف'), [18]);
    expect(surahs('18'), [18]);
    expect(surahs('baqara'), [2]);
    expect(surahs('al baqara'), [2]);
    expect(surahs('الإخلاص'), [112]);
    expect(search.find('18').verses, isEmpty);
  });

  test('finds nothing for nothing', () {
    for (final query in ['', '  ', 'ا', 'zzzz', '؟']) {
      expect(search.find(query).verses, isEmpty, reason: query);
    }
  });
}
