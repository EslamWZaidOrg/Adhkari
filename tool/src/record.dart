import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';

typedef Json = Map<String, dynamic>;

abstract final class Paths {
  static const adhkar = 'content/adhkar.json';
  static const rules = 'content/import_rules.json';
  static const manifest = 'content/raw/sources.json';
  static const seenArabic = 'content/raw/seen-arabic/ar.json';
  static const seenArabicEnglish = 'content/raw/seen-arabic/en.json';
  static const ownerFile = 'content/raw/owner/adhkar.csv';
  static const tanzil = 'content/raw/tanzil/quran-uthmani.xml';
  static const tafsir = 'content/raw/quranenc/arabic_moyassar.json';
  static const hadeethEnc = 'content/raw/hadeethenc/ar-subset.csv';
  static const hadithSelection = 'content/hadith_adhkar.json';
  static const quranSelection = 'content/quran_duas.json';
  static const hadithArabic = 'content/raw/hadeethenc/adhkar-ar.csv';
  static const hadithEnglish = 'content/raw/hadeethenc/adhkar-en.csv';
  static const todo = 'docs/CONTENT_TODO.md';
  static const reviewCsv = 'content/review/adhkar_review.csv';
  static const translationCsv = 'content/review/translation_review.csv';
}

abstract final class ReviewStatus {
  static const pending = 'pending';
  static const approved = 'approved';
  static const rejected = 'rejected';
  static const needsWork = 'needs_work';
  static const all = {pending, approved, rejected, needsWork};
}

const allCategories = {
  'best',
  'morning', 'evening', 'sleep', 'waking', 'after_prayer', //
  'places', 'adhan', 'prayer', 'food', 'travel', 'hajj', 'nature', //
  'distress', 'illness', 'funeral', 'life', 'duas', 'quran_duas', //
  'istighfar', 'dhikr', 'hadiths',
};

/// Sayings that are read and shared, not counted. A record of this category
/// has no other one.
const hadithsCategory = 'hadiths';

String hashOf(Object? value) =>
    sha256.convert(utf8.encode(jsonEncode(value))).toString();

/// Hash of everything a reviewer reads. A CSV row is refused when this changed
/// after the export.
String contentHash(Json record) => hashOf([
  for (final key in const [
    'id',
    'categories',
    'text_before',
    'text',
    'quran_refs',
    'repeat',
    'virtue',
    'source_text',
    'vocabulary',
  ])
    record[key],
  // Added later. Left out when empty, so older hashes and review sheets stay
  // valid.
  for (final key in const ['occasion', 'hadith', 'virtue_quote'])
    if (record[key] != null) record[key],
]);

/// Seals an approval: the validator fails if an approved record is edited
/// without going through review again.
String approvalHash(Json record) =>
    hashOf([contentHash(record), record['grade'], record['grade_by']]);

/// The categories of [record] as the app sees them: its own and those added by
/// content/import_rules.json, which are not part of what was reviewed.
List<String> shownCategories(Json record) => [
  ...(record['categories'] as List).cast<String>(),
  ...?(record['also_in'] as List?)?.cast<String>(),
];

bool isQuran(Json record) => (record['quran_refs'] as List).isNotEmpty;

List<Json> readRecords([String path = Paths.adhkar]) {
  final file = File(path);
  if (!file.existsSync()) return [];
  final root = jsonDecode(file.readAsStringSync()) as Json;
  return (root['adhkar'] as List).cast<Json>();
}

void writeRecords(List<Json> records, [String path = Paths.adhkar]) =>
    writeJson(path, {'schema_version': 1, 'adhkar': records});

void writeJson(String path, Object? value) {
  File(path)
    ..parent.createSync(recursive: true)
    ..writeAsStringSync(
      '${const JsonEncoder.withIndent('  ').convert(value)}\n',
    );
}

Json readJson(String path) => jsonDecode(File(path).readAsStringSync()) as Json;

String? blankToNull(String? value) {
  final trimmed = value?.trim() ?? '';
  return trimmed.isEmpty ? null : trimmed;
}
