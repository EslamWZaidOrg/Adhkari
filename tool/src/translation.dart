import 'csv.dart';
import 'record.dart';
import 'review.dart';

/// Text fields of `translation_en`.
const translationFields = [
  'text',
  'transliteration',
  'virtue',
  'source_text',
  'vocabulary',
];

/// Covers the Arabic text too: a translation has to be read again when the
/// text it translates changes.
String translationHash(Json record) => hashOf([
  contentHash(record),
  for (final field in translationFields)
    (record['translation_en'] as Json)[field],
  for (final field in optionalTranslationFields)
    ?(record['translation_en'] as Json)[field],
]);

/// Present only where the source has them.
const optionalTranslationFields = ['occasion', 'hadith'];

/// A new, unreviewed translation.
Json pendingTranslation(Json fields) => {
  ...fields,
  'source_hash': hashOf(fields),
  ..._pending,
};

/// Adds the English file of the same dataset as a pending draft. Returns the
/// ids whose reviewed translation has to be reviewed again.
List<String> importEnglish({
  required List<Json> records,
  required List<Json> items,
}) {
  final reopened = <String>[];
  final byId = {for (final r in records) r['id'] as String: r};
  for (final item in items) {
    final order = '${item['order']}'.padLeft(3, '0');
    final record = byId['morning-evening-$order'];
    if (record == null) throw FormatException('No record for item $order');
    String? field(String key) => blankToNull(item[key] as String?);
    final fields = <String, dynamic>{
      // The file does not name the translator of the verses, so their license
      // is unknown and they are left out.
      'text': isQuran(record) ? null : field('translation'),
      'transliteration': field('transliteration'),
      'virtue': field('fadl'),
      'source_text': field('source'),
      'vocabulary': field('explanation_of_hadith_vocabulary'),
    };
    final sourceHash = hashOf(fields);
    final old = record['translation_en'] as Json?;
    if (old?['reviewed_by'] != null && old!['source_hash'] == sourceHash) {
      continue;
    }
    if (old?['reviewed_by'] != null) reopened.add(record['id'] as String);
    record['translation_en'] = pendingTranslation(fields);
  }
  return reopened;
}

const _pending = {
  'review_status': ReviewStatus.pending,
  'reviewed_by': null,
  'reviewed_at': null,
  'review_note': null,
  'approval_hash': null,
};

/// Withdraws a decision about a translation whose Arabic text has changed.
void reopenTranslation(Json record) {
  final old = record['translation_en'] as Json?;
  if (old != null) record['translation_en'] = {...old, ..._pending};
}

List<String> validateTranslation(Json record) {
  final translation = record['translation_en'] as Json?;
  if (translation == null) return const [];
  bool filled(String key) => blankToNull(translation[key] as String?) != null;
  final status = translation['review_status'];
  return [
    if (!ReviewStatus.all.contains(status))
      'unknown translation status $status',
    if (status == ReviewStatus.approved) ...[
      if (!filled('text') && !isQuran(record))
        'translation approved without a text',
      if (!filled('reviewed_by') || !filled('reviewed_at'))
        'translation approved without a reviewer and date',
      if (translation['approval_hash'] != translationHash(record))
        'translation changed after approval',
    ],
  ];
}

/// Column titles of the translation review sheet.
abstract final class TCol {
  static const id = Col.id;
  static const arabic = 'النص العربي';
  static const text = 'الترجمة';
  static const transliteration = 'النطق بحروف إنجليزية';
  static const virtue = 'الفضل بالإنجليزية';
  static const source = 'التخريج بالإنجليزية';
  static const vocabulary = 'المعاني بالإنجليزية';
  static const occasion = 'الموقف بالإنجليزية';
  static const hadith = 'الحديث كامل بالإنجليزية';
  static const status = Col.status;
  static const decision = Col.decision;
  static const reviewer = Col.reviewer;
  static const note = Col.note;
  static const hash = Col.hash;

  /// The review columns come in the same order as [translationFields].
  static const shown = [text, transliteration, virtue, source, vocabulary];
  static final fixes = [for (final name in shown) 'تصحيح $name'];

  /// Sheets sent before these columns existed are still accepted.
  static const optional = {occasion, hadith};
  static final all = [
    id,
    arabic,
    ...shown,
    occasion,
    hadith,
    status,
    decision,
    reviewer,
    note,
    ...fixes,
    hash, //
  ];
}

String buildTranslationCsv(List<Json> records) => encodeCsv([
  TCol.all,
  for (final record in records)
    if (record['translation_en'] case final Json translation)
      [
        record['id'] as String,
        record['text'] as String,
        for (final field in translationFields)
          notFormula(translation[field] as String? ?? ''),
        for (final field in optionalTranslationFields)
          notFormula(translation[field] as String? ?? ''),
        statusLabel(translation),
        '',
        translation['reviewed_by'] as String? ?? '',
        translation['review_note'] as String? ?? '',
        for (final _ in translationFields) '',
        translationHash(record),
      ],
]);

bool isTranslationSheet(String csv) =>
    decodeCsv(csv).any((row) => row.any((c) => c.trim() == TCol.arabic));

/// Applies the decisions of a translation reviewer to [records] in place.
ReviewResult applyTranslationReview({
  required List<Json> records,
  required String csv,
  required DateTime now,
}) {
  final result = ReviewResult();
  final rows = rowsAsMaps(decodeCsv(csv), TCol.id);
  final missing = TCol.all.where(
    (c) => !TCol.optional.contains(c) && rows.isNotEmpty && rows[0][c] == null,
  );
  if (missing.isNotEmpty) {
    throw FormatException('أعمدة ناقصة: ${missing.join('، ')}');
  }
  final byId = {for (final r in records) r['id'] as String: r};
  final seen = <String>{};
  for (final row in rows) {
    final decision = blankToNull(row[TCol.decision]);
    if (decision == null) continue;
    final id = row[TCol.id]!.trim();
    final record = byId[id];
    final problem = !seen.add(id)
        ? 'الصف مكرر'
        : record?['translation_en'] == null
        ? 'المعرّف غير موجود'
        : _apply(record!, row, decision, now);
    problem == null
        ? result.applied.add(id)
        : result.refused.add('$id: $problem');
  }
  return result;
}

/// Returns why the row was refused, or null after applying it.
String? _apply(
  Json record,
  Map<String, String> row,
  String decision,
  DateTime at,
) {
  final status = decisions[decision];
  if (status == null) {
    return 'قرار غير معروف «$decision». ${decisions.keys.join(' / ')}';
  }
  if (row[TCol.hash]!.trim() != translationHash(record)) {
    return 'السجل تغيّر بعد التصدير. صدّر الملف من جديد';
  }
  final reviewer = blankToNull(row[TCol.reviewer]);
  if (reviewer == null) return 'اسم المراجع ناقص';

  final old = record['translation_en'] as Json;
  final fields = <String, dynamic>{...old};
  for (final (i, field) in translationFields.indexed) {
    String lines(String? text) => (text ?? '').replaceAll('\r\n', '\n').trim();
    if (lines(row[TCol.shown[i]]) != lines(old[field] as String?)) {
      return 'عمود «${TCol.shown[i]}» اتعدّل. اكتب في «${TCol.fixes[i]}»';
    }
    final fix = lines(row[TCol.fixes[i]]);
    if (fix.isNotEmpty) fields[field] = fix == deleteWord ? null : fix;
  }
  if (status == ReviewStatus.approved &&
      fields['text'] == null &&
      !isQuran(record)) {
    return 'الترجمة فارغة';
  }
  final translation = record['translation_en'] = <String, dynamic>{
    ...fields,
    'review_status': status,
    'reviewed_by': reviewer,
    'reviewed_at': at.toUtc().toIso8601String().substring(0, 10),
    'review_note': blankToNull(row[TCol.note]),
    'approval_hash': null,
  };
  if (status == ReviewStatus.approved) {
    translation['approval_hash'] = translationHash(record);
  }
  return null;
}
