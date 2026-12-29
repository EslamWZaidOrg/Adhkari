import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/src/csv.dart';
import '../../tool/src/importer.dart';
import '../../tool/src/quran.dart';
import '../../tool/src/record.dart';
import '../../tool/src/review.dart';
import '../../tool/src/validator.dart';

void main() {
  test('content/adhkar.json passes the validator', () {
    final records = readRecords();
    expect(records, isNotEmpty);
    expect(validateRecords(records, QuranText.load()), isEmpty);
  });

  test('every dhikr taken from a hadith is an exact part of it', () {
    Map<String, String> texts(String path) => {
      for (final row in rowsAsMaps(
        decodeCsv(File(path).readAsStringSync()),
        'id',
      ))
        row['id']!: row['hadith_text']!,
    };
    final arabic = texts(Paths.hadithArabic);
    final english = texts(Paths.hadithEnglish);
    final records = readRecords().where((r) => r['hadith'] != null);
    expect(records.length, greaterThan(100));
    for (final r in records) {
      final id = r['id'] as String;
      expect(arabic[id.split('-')[1]]!.trim(), r['hadith'], reason: id);
      if (!isQuran(r)) {
        expect(
          arabic.values.any((h) => h.contains(r['text'] as String)),
          isTrue,
          reason: id,
        );
      }
      final translation = (r['translation_en'] as Json?)?['text'] as String?;
      if (translation != null) {
        expect(english[id.split('-')[1]], contains(translation), reason: id);
      }
    }
  });

  test('every quoted virtue is an exact part of its own hadith', () {
    final quoted = readRecords().where((r) => r['virtue_quote'] != null);
    expect(quoted, isNotEmpty);
    for (final r in quoted) {
      expect(r['hadith'], contains(r['virtue_quote']), reason: '${r['id']}');
    }
  });

  test('the best chapter holds only records whose virtue has a source', () {
    final best = readRecords()
        .where((r) => shownCategories(r).contains('best'))
        .toList();
    expect(best.length, inInclusiveRange(40, 60));
    for (final r in best) {
      final id = '${r['id']}';
      // Verses without a hadith claim nothing.
      expect(r['virtue'] ?? r['hadith'], isNotNull, reason: id);
      expect(shownCategories(r), isNot(contains(hadithsCategory)), reason: id);
      expect(
        flagsFor(r, const {'flags': <String, dynamic>{}}),
        contains(contains('تحريري')),
        reason: id,
      );
    }
  });
}
