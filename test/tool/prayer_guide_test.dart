import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/src/prayer_guide.dart';
import '../../tool/src/quran.dart';
import '../../tool/src/record.dart';
import '../../tool/src/tafsir.dart';

void main() {
  final quran = QuranText.load();
  final tafsir = readTafsir(quran);
  final hadiths = hadithRows(File(Paths.hadithArabic).readAsStringSync());
  final selection = readJson(guideSelection);

  Json build(Json from, {bool approvedOnly = false}) => buildPrayerGuide(
    selection: from,
    hadiths: hadiths,
    quran: quran,
    tafsir: tafsir,
    hadithVersion: '1.9.0',
    approvedOnly: approvedOnly,
  );

  Json one(Map<String, Object> entry) => {
    'items': [
      {
        'section': 'verses',
        'prayers': ['fajr'],
        'review_status': 'pending',
        ...entry,
      },
    ],
  };

  test('every text is copied unchanged from its source', () {
    final items = (build(selection)['items'] as List).cast<Json>();
    expect(items, hasLength((selection['items'] as List).length));
    for (final item in items) {
      if (item['verse'] case final Json verse) {
        final surah = verse['surah'] as int;
        final ayah = verse['ayah'] as int;
        expect(
          verse['text'],
          quran.textFor([
            {'surah': surah, 'from': ayah, 'to': ayah},
          ]),
        );
        expect(verse['tafsir'], tafsir[surah - 1][ayah - 1]);
      } else {
        final hadith = item['hadith'] as Json;
        final row = hadiths[hadith['number']]!;
        expect(hadith['text'], row['hadith_text']!.trim());
        expect(hadith['grade'], row['grade']!.trim());
        expect(hadith['takhrij'], row['takhrij']!.trim());
        expect(hadith['explanation'], row['explanation']!.trim());
        // A summary line is a piece of its row, never composed.
        if (item['summary'] case final Json summary) {
          expect(row[summary['field']], contains(summary['text']));
        }
      }
    }
  });

  test('nothing is marked approved by the project', () {
    expect(
      (selection['items'] as List).map((i) => (i as Json)['review_status']),
      everyElement(isNot(ReviewStatus.approved)),
    );
    expect(build(selection, approvedOnly: true)['items'], isEmpty);
  });

  test('a rejected entry is not shipped', () {
    final guide = build(
      one({
        'verse': [17, 78],
        'review_status': 'rejected',
      }),
    );
    expect(guide['items'], isEmpty);
  });

  test('a verse needs a tafsir that names its prayer', () {
    expect(
      () => build(
        one({
          'verse': [1, 1],
        }),
      ),
      throwsFormatException,
    );
  });

  test('a hadith stands only under a prayer it names', () {
    // It speaks of the Asr prayer alone.
    expect(() => build(one({'hadith': '6261'})), throwsFormatException);
  });

  test('a step belongs to how to pray, and a summary to its source', () {
    expect(
      () => build(one({'hadith': '3185', 'section': 'how_to'})),
      throwsFormatException,
    );
    expect(
      () => build(
        one({
          'hadith': '6261',
          'prayers': ['asr'],
          'summary': {'field': 'title', 'from': 'a', 'to': 'b'},
        }),
      ),
      throwsFormatException,
    );
  });

  test('a number that content/raw does not have stops the build', () {
    expect(() => build(one({'hadith': '1'})), throwsFormatException);
  });

  test('an entry is a verse or a hadith, on a known page', () {
    expect(() => build(one({})), throwsFormatException);
    expect(
      () => build(
        one({
          'hadith': '3591',
          'prayers': ['sunrise'],
        }),
      ),
      throwsFormatException,
    );
  });
}
