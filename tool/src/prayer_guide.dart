import 'dart:io';

import 'arabic.dart';
import 'csv.dart';
import 'quran.dart';
import 'record.dart';
import 'tafsir.dart';

const guideSelection = 'content/prayer_guide.json';

const guideSections = {
  'rakaat', 'sunnah', 'voice', 'how_to', 'verses', 'hadiths', //
};

/// The words a tafsir uses for each prayer, as [normalizedWords] gives them.
const _prayerNames = {
  'fajr': ['الفجر', 'الصبح'],
  'dhuhr': ['الظهر'],
  'asr': ['العصر'],
  'maghrib': ['المغرب'],
  'isha': ['العشاء'],
};

List<Json> _items(Json selection) => (selection['items'] as List).cast<Json>();

/// HadeethEnc numbers the prayer pages quote.
Set<String> guideHadiths(Json selection) => {
  for (final item in _items(selection))
    if (item['hadith'] != null) '${item['hadith']}',
};

/// The rows of a HadeethEnc file by number, each as column name to value.
Map<String, Map<String, String>> hadithRows(String csv) {
  final rows = decodeCsv(csv);
  final head = rows.indexWhere((row) => row.first == 'id');
  return {
    for (final row in rows.skip(head + 1))
      row.first: Map.fromIterables(rows[head], row),
  };
}

/// The prayer pages with their texts, copied unchanged. With [approvedOnly]
/// only reviewed entries are kept; rejected ones never are.
Json buildPrayerGuide({
  required Json selection,
  required Map<String, Map<String, String>> hadiths,
  required QuranText quran,
  required List<List<String>> tafsir,
  required String hadithVersion,
  bool approvedOnly = false,
}) {
  final items = <Json>[];
  for (final item in _items(selection)) {
    final section = item['section'];
    final prayers = (item['prayers'] as List).cast<String>();
    final status = item['review_status'];
    if (!guideSections.contains(section) ||
        prayers.isEmpty ||
        !prayers.every(_prayerNames.containsKey) ||
        !ReviewStatus.all.contains(status) ||
        (item['verse'] == null) == (item['hadith'] == null)) {
      throw FormatException('Bad prayer guide entry: $item');
    }
    final Json quote;
    if (item['verse'] case [final int surah, final int ayah]) {
      final text = quran.textFor([
        {'surah': surah, 'from': ayah, 'to': ayah},
      ]);
      final meaning = tafsir[surah - 1][ayah - 1];
      final words = normalizedWords(meaning);
      for (final prayer in prayers) {
        // A verse is on a page only when its tafsir names that prayer.
        final names = _prayerNames[prayer]!.expand(normalizedWords);
        if (!names.any((name) => words.any((w) => w.endsWith(name)))) {
          throw FormatException('The tafsir of $surah:$ayah names no $prayer');
        }
      }
      quote = {
        'verse': {
          'surah': surah,
          'surah_name': quran.surahName(surah),
          'ayah': ayah,
          'text': text,
          'tafsir': meaning,
        },
      };
    } else {
      final number = '${item['hadith']}';
      final row =
          hadiths[number] ??
          (throw FormatException('HadeethEnc $number is not in content/raw'));
      final grade = row['grade']!.trim();
      if (!grade.startsWith('صحيح') && !grade.startsWith('حسن')) {
        throw FormatException('HadeethEnc $number is graded "$grade"');
      }
      quote = {
        'hadith': {
          'number': number,
          'text': row['hadith_text']!.trim(),
          'grade': grade,
          'takhrij': row['takhrij']!.trim(),
        },
      };
    }
    if (status == ReviewStatus.rejected) continue;
    if (approvedOnly && status != ReviewStatus.approved) continue;
    items.add({'section': section, 'prayers': prayers, ...quote});
  }
  return {'hadith_version': hadithVersion, 'items': items};
}

/// Writes the asset of one flavor from content/raw.
void writePrayerGuideAsset(
  String path, {
  required QuranText quran,
  required bool approvedOnly,
}) {
  final source = (readJson(Paths.manifest)['sources'] as List)
      .cast<Json>()
      .firstWhere((s) => s['file'] == Paths.hadithArabic);
  writeJson(
    path,
    buildPrayerGuide(
      selection: readJson(guideSelection),
      hadiths: hadithRows(File(Paths.hadithArabic).readAsStringSync()),
      quran: quran,
      tafsir: readTafsir(quran),
      // "v1.9.0 (2026-12-23)" -> "1.9.0".
      hadithVersion: (source['version'] as String)
          .split(' ')
          .first
          .replaceFirst('v', ''),
      approvedOnly: approvedOnly,
    ),
  );
}
