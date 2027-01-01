import 'dart:io';

import 'arabic.dart';
import 'csv.dart';
import 'hadeethenc.dart';
import 'quran.dart';
import 'record.dart';
import 'tafsir.dart';

const guideSelection = 'content/prayer_guide.json';

const guideSections = {
  'times', 'rakaat', 'sunnah', 'voice', 'how_to', 'virtue', 'verses', //
  'hadiths',
};

/// The steps of the prayer, in their order.
const guideSteps = [
  'summary', 'wudu', 'opening', 'hands', 'dua', 'fatiha', 'surah', //
  'bowing', 'bowing_words', 'rising', 'prostration', 'between', 'tashahhud',
  'blessing', 'before_salam', 'salam',
];

/// The columns of a HadeethEnc row that a summary line may be cut from.
const _summaryFields = {'hadith_text', 'explanation', 'benefits'};

/// The words the sources use for each prayer.
const _prayerNames = {
  'fajr': ['الفجر', 'الصبح', 'الغداة', 'البردين'],
  'dhuhr': ['الظهر'],
  'asr': ['العصر', 'البردين'],
  'maghrib': ['المغرب'],
  'isha': ['العشاء'],
};

/// Words that speak of all five at once.
const _allPrayers = ['الصلوات الخمس', 'لكل صلاة'];

List<Json> _items(Json selection) =>
    (selection['items'] as List).cast<Json>();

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

/// A page shows only what names its prayer.
void _checkNames(String source, List<String> prayers, String what) {
  final words = normalizedWords(source);
  if (_allPrayers.any(
    (phrase) => words.join(' ').contains(normalizedWords(phrase).join(' ')),
  )) {
    return;
  }
  for (final prayer in prayers) {
    final names = _prayerNames[prayer]!.expand(normalizedWords);
    if (!names.any((name) => words.any((w) => w.endsWith(name)))) {
      throw FormatException('$what names no $prayer');
    }
  }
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
    final step = item['step'];
    if (!guideSections.contains(section) ||
        prayers.isEmpty ||
        !prayers.every(_prayerNames.containsKey) ||
        !ReviewStatus.all.contains(status) ||
        (section == 'how_to') != (step != null) ||
        (step != null && !guideSteps.contains(step)) ||
        (item['verse'] == null) == (item['hadith'] == null)) {
      throw FormatException('Bad prayer guide entry: $item');
    }
    final Json quote;
    if (item['verse'] case [final int surah, final int ayah]) {
      final text = quran.textFor([
        {'surah': surah, 'from': ayah, 'to': ayah},
      ]);
      final meaning = tafsir[surah - 1][ayah - 1];
      _checkNames(meaning, prayers, 'The tafsir of $surah:$ayah');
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
      final text = row['hadith_text']!.trim();
      final explanation = row['explanation']!.trim();
      // A step of the prayer is a step of every prayer.
      if (section != 'how_to') {
        _checkNames('$text\n$explanation', prayers, 'HadeethEnc $number');
      }
      Json? summary;
      if (item['summary'] case final Json cut) {
        final field = cut['field'];
        if (!_summaryFields.contains(field)) {
          throw FormatException('No summary from "$field"');
        }
        summary = {
          'field': field,
          'text': excerpt(
            row[field]!,
            cut['from'] as String,
            cut['to'] as String,
          ),
        };
      }
      quote = {
        'hadith': {
          'number': number,
          'text': text,
          'explanation': explanation,
          'grade': grade,
          'takhrij': row['takhrij']!.trim(),
        },
        'summary': ?summary,
      };
    }
    if (status == ReviewStatus.rejected) continue;
    if (approvedOnly && status != ReviewStatus.approved) continue;
    items.add({
      'section': section,
      'prayers': prayers,
      'step': ?step,
      ...quote,
    });
  }
  // The steps in the order of the prayer, whatever the order of the file.
  final steps = [
    for (final step in guideSteps) ...items.where((i) => i['step'] == step),
  ];
  return {
    'hadith_version': hadithVersion,
    'items': [...items.where((i) => i['step'] == null), ...steps],
  };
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
