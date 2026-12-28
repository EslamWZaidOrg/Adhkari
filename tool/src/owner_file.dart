import 'importer.dart';
import 'quran.dart';
import 'record.dart';
import 'review.dart';

const _dataset = 'owner-file';

/// Columns of the file for sections that have no public dataset. The empty
/// template is content/templates/new_adhkar.csv.
abstract final class OwnerCol {
  static const categories = 'القسم';
  static const order = 'الترتيب';
  static const before = 'قبل النص';
  static const text = 'النص';
  static const verses = 'الآيات (مثال 112:1-4)';
  static const repeat = 'العدد';
  static const virtue = 'الفضل';
  static const source = 'التخريج';
  static const vocabulary = 'المعاني';

  static const all = [
    categories, order, before, text, verses, repeat, virtue, source, //
    vocabulary,
  ];
}

/// Reads [csv] into pending records. A row has either a text or a verse
/// reference; the text of verses always comes from Tanzil.
ImportResult importOwnerFile({
  required List<List<String>> csv,
  required QuranText quran,
  required List<Json> previous,
}) {
  final rows = rowsAsMaps(csv, OwnerCol.categories);
  final ids = <String>{};
  final fresh = <Json>[];
  for (final (i, row) in rows.indexed) {
    Never fail(String message) =>
        throw FormatException('الصف ${i + 1}: $message');
    String? cell(String column) {
      if (!row.containsKey(column)) fail('العمود «$column» ناقص');
      return blankToNull(row[column]!.replaceAll('\r\n', '\n'));
    }

    final categories = parseCategories(cell(OwnerCol.categories));
    if (categories == null) fail('القسم ناقص');
    final order = parsePositive(cell(OwnerCol.order), OwnerCol.order);
    if (order == null) fail('الترتيب ناقص');
    final repeat = parsePositive(cell(OwnerCol.repeat), OwnerCol.repeat);
    if (repeat == null) fail('العدد ناقص');
    final refs = _parseRefs(cell(OwnerCol.verses));
    final text = cell(OwnerCol.text);
    if (refs.isEmpty == (text == null)) {
      fail('اكتب النص أو رقم الآيات، واحد منهم بس');
    }
    final id = '${categories.first}-${'$order'.padLeft(3, '0')}';
    if (!ids.add(id)) fail('الترتيب $order مكرر في نفس القسم');

    final source = cell(OwnerCol.source);
    final record = <String, dynamic>{
      'id': id,
      'categories': categories,
      'order': order,
      'text_before': cell(OwnerCol.before),
      'text': text ?? quran.textFor(refs),
      'quran_refs': refs,
      'repeat': repeat,
      'virtue': cell(OwnerCol.virtue),
      'source_text': source,
      'grade': null,
      'grade_by': null,
      'suggested_grade': refs.isEmpty ? suggestGrade(source ?? '') : null,
      'vocabulary': cell(OwnerCol.vocabulary),
      'priority': null,
    };
    fresh.add({
      ...record,
      'origin': {
        'dataset': _dataset,
        'commit': null,
        'source_id': id,
        'source_hash': contentHash(record),
      },
      'review_status': ReviewStatus.pending,
      'reviewed_by': null,
      'reviewed_at': null,
      'review_note': null,
      'approval_hash': null,
    });
  }
  return mergeRecords(fresh: fresh, previous: previous, dataset: _dataset);
}

/// Reads "112:1-4; 2:255".
List<Json> _parseRefs(String? value) => [
  for (final part in (value ?? '').split(RegExp('[;؛\n]')))
    if (blankToNull(part) case final ref?)
      switch (RegExp(r'^(\d+)\s*:\s*(\d+)(?:\s*-\s*(\d+))?$')
          .firstMatch(westernDigits(ref))) {
        final match? => {
          'surah': int.parse(match[1]!),
          'from': int.parse(match[2]!),
          'to': int.parse(match[3] ?? match[2]!),
        },
        null => throw FormatException('رقم آية غير مفهوم: $ref'),
      },
];
