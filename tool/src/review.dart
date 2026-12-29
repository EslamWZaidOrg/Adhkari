import 'arabic.dart';
import 'csv.dart';
import 'importer.dart';
import 'record.dart';
import 'translation.dart';

/// Column titles in the review sheet. The reviewer fills in the last group.
abstract final class Col {
  static const id = 'المعرّف';
  static const categories = 'الوقت';
  static const alsoIn = 'أقسام إضافية';
  static const before = 'قبل النص';
  static const text = 'النص';
  static const quran = 'الآيات';
  static const repeat = 'العدد';
  static const virtue = 'الفضل';
  static const virtueQuote = 'الفضل المقتطع من الحديث';
  static const source = 'التخريج';
  static const vocabulary = 'المعاني';
  static const hadith = 'نص الحديث في المصدر';
  static const suggestedGrade = 'عبارات عن الحكم وردت في التخريج';
  static const similar = 'أحاديث مشابهة من HadeethEnc.com';
  static const occasion = 'الموقف';
  static const fixOccasion = 'تصحيح الموقف';
  static const flags = 'أسئلة للمراجع';
  static const status = 'الحالة الحالية';
  static const hash = 'بصمة (لا تغيّرها)';

  static const decision = 'القرار';
  static const reviewer = 'اسم المراجع';
  static const grade = 'الحكم';
  static const gradeBy = 'من حكم به';
  static const priority = 'الأولوية';
  static const note = 'ملاحظات المراجع';
  static const fixCategories = 'تصحيح الوقت';
  static const fixBefore = 'تصحيح ما قبل النص';
  static const fixText = 'تصحيح النص';
  static const fixRepeat = 'تصحيح العدد';
  static const fixVirtue = 'تصحيح الفضل';
  static const fixVirtueQuote = 'تصحيح الفضل المقتطع';
  static const fixSource = 'تصحيح التخريج';
  static const fixVocabulary = 'تصحيح المعاني';

  /// Sheets sent before these columns existed are still accepted.
  static const optional = {
    occasion,
    fixOccasion,
    alsoIn,
    virtueQuote,
    fixVirtueQuote,
  };

  static const all = [
    id,
    categories,
    alsoIn,
    occasion,
    before,
    text,
    quran,
    repeat,
    virtue,
    virtueQuote,
    source, //
    vocabulary, hadith, suggestedGrade, similar, flags, status,
    decision, reviewer, grade, gradeBy, priority, note,
    fixCategories,
    fixOccasion,
    fixBefore,
    fixText,
    fixRepeat,
    fixVirtue,
    fixVirtueQuote,
    fixSource,
    fixVocabulary, hash,
  ];
}

const decisions = {
  'معتمد': ReviewStatus.approved,
  'مرفوض': ReviewStatus.rejected,
  'يحتاج تعديل': ReviewStatus.needsWork,
};

/// Written in a correction cell to empty the field.
const deleteWord = 'احذف';

const categoryNames = {
  'best': 'أفضل الأذكار',
  'morning': 'صباح',
  'evening': 'مساء',
  'sleep': 'نوم',
  'waking': 'استيقاظ',
  'after_prayer': 'بعد الصلاة',
  'places': 'الدخول والخروج',
  'adhan': 'الأذان والوضوء',
  'prayer': 'داخل الصلاة',
  'food': 'الطعام والصيام',
  'travel': 'السفر',
  'hajj': 'الحج والعمرة',
  'nature': 'المطر والريح والهلال',
  'distress': 'الكرب والهم',
  'illness': 'المرض والألم',
  'funeral': 'الجنازة وزيارة القبور',
  'life': 'مواقف يومية',
  'duas': 'أدعية جامعة',
  'quran_duas': 'أدعية من القرآن',
  'istighfar': 'استغفار وتوبة',
  'dhikr': 'ذكر في أي وقت',
  'hadiths': 'أحاديث قصيرة',
};

String _categoriesLabel(Json record) =>
    (record['categories'] as List).map((c) => categoryNames[c]).join(' + ');

String statusLabel(Json record) => decisions.entries
    .firstWhere(
      (e) => e.value == record['review_status'],
      orElse: () => const MapEntry('لم يُراجع', ''),
    )
    .key;

/// Builds the review sheet. [hadithByOrder] and [hadeethEnc] are reference
/// material for the reviewer and are never imported into the app.
String buildReviewCsv({
  required List<Json> records,
  required Json rules,
  required Map<String, String> hadithByOrder,
  required List<Map<String, String>> hadeethEnc,
}) {
  final rows = <List<String>>[Col.all];
  for (final record in records) {
    final sourceId = (record['origin'] as Json)['source_id'] as String;
    final values = <String, String>{
      Col.id: record['id'] as String,
      Col.categories: _categoriesLabel(record),
      // For information: changed in content/import_rules.json, not here.
      Col.alsoIn: [
        for (final c in record['also_in'] as List? ?? const [])
          categoryNames[c],
      ].join(' + '),
      Col.occasion: record['occasion'] as String? ?? '',
      Col.before: record['text_before'] as String? ?? '',
      Col.text: record['text'] as String,
      Col.quran: (record['quran_refs'] as List)
          .map(
            (r) =>
                'سورة ${r['surah']}، من ${r['from']} إلى ${r['to']}'
                '${r['cut_start'] == true || r['cut_end'] == true ? ' (جزء من الآية)' : ''}',
          )
          .join('\n'),
      Col.repeat: '${record['repeat']}',
      Col.virtue: record['virtue'] as String? ?? '',
      Col.virtueQuote: record['virtue_quote'] as String? ?? '',
      Col.source: record['source_text'] as String? ?? '',
      Col.vocabulary: record['vocabulary'] as String? ?? '',
      Col.hadith: record['hadith'] as String? ?? hadithByOrder[sourceId] ?? '',
      Col.suggestedGrade: record['suggested_grade'] as String? ?? '',
      Col.similar: _similar(record['text'] as String, hadeethEnc),
      Col.flags: flagsFor(record, rules).join('\n'),
      Col.status: statusLabel(record),
      Col.reviewer: record['reviewed_by'] as String? ?? '',
      Col.grade: record['grade'] as String? ?? '',
      Col.gradeBy: record['grade_by'] as String? ?? '',
      Col.priority: '${record['priority'] ?? ''}',
      Col.note: record['review_note'] as String? ?? '',
      Col.hash: contentHash(record),
    };
    rows.add([for (final c in Col.all) notFormula(values[c] ?? '')]);
  }
  return encodeCsv(rows);
}

/// A leading space stops spreadsheets from reading "- text" as a formula.
String notFormula(String value) =>
    value.startsWith(RegExp(r'[=+\-@]')) ? ' $value' : value;

String _similar(String text, List<Map<String, String>> hadeethEnc) {
  final scored = [
    for (final h in hadeethEnc) (phraseOverlap(text, h['hadith_text']!), h),
  ]..sort((a, b) => b.$1.compareTo(a.$1));
  return scored
      .where((s) => s.$1 >= 0.5)
      .take(3)
      .map((s) => s.$2)
      .map((h) => '${h['title']}\n${h['grade']}، ${h['takhrij']}\n${h['link']}')
      .join('\n\n');
}

/// Turns CSV rows with a header (and an optional preamble) into maps.
List<Map<String, String>> rowsAsMaps(List<List<String>> rows, String firstCol) {
  final headerIndex = rows.indexWhere((r) => r.first.trim() == firstCol);
  if (headerIndex < 0) {
    throw FormatException('Header row starting with "$firstCol" not found');
  }
  final header = rows[headerIndex].map((c) => c.trim()).toList();
  return [
    for (final row in rows.skip(headerIndex + 1))
      {
        for (var i = 0; i < header.length; i++)
          header[i]: i < row.length ? row[i] : '',
      },
  ];
}

class ReviewResult {
  final List<String> applied = [];

  /// Messages, in Arabic, for rows that were refused.
  final List<String> refused = [];
}

/// Applies the reviewer's decisions to [records] in place. A refused row
/// leaves its record untouched.
ReviewResult applyReview({
  required List<Json> records,
  required String csv,
  required DateTime now,
}) {
  final result = ReviewResult();
  final rows = rowsAsMaps(decodeCsv(csv), Col.id);
  final missing = Col.all.where(
    (c) => !Col.optional.contains(c) && rows.isNotEmpty && rows[0][c] == null,
  );
  if (missing.isNotEmpty) {
    throw FormatException('أعمدة ناقصة: ${missing.join('، ')}');
  }

  final seen = <String>{};
  for (final row in rows) {
    final decision = blankToNull(row[Col.decision]);
    if (decision == null) continue;
    final id = row[Col.id]!.trim();
    final index = records.indexWhere((r) => r['id'] == id);
    try {
      if (!seen.add(id)) throw const _Refused('الصف مكرر');
      if (index < 0) throw const _Refused('المعرّف غير موجود');
      records[index] = _applyRow(records[index], row, decision, now);
      result.applied.add(id);
    } on _Refused catch (e) {
      result.refused.add('$id: ${e.message}');
    }
  }
  return result;
}

class _Refused implements Exception {
  const _Refused(this.message);
  final String message;
}

Json _applyRow(
  Json old,
  Map<String, String> row,
  String decision,
  DateTime at,
) {
  final status = decisions[decision];
  if (status == null) {
    throw _Refused('قرار غير معروف «$decision». ${decisions.keys.join(' / ')}');
  }
  if (row[Col.hash]!.trim() != contentHash(old)) {
    throw const _Refused('السجل تغيّر بعد التصدير. صدّر الملف من جديد');
  }
  if (_sameLines(row[Col.text]!) != _sameLines(old['text'] as String)) {
    throw const _Refused('عمود «النص» اتعدّل. اكتب التصحيح في «تصحيح النص»');
  }
  final reviewer = blankToNull(row[Col.reviewer]);
  if (reviewer == null) throw const _Refused('اسم المراجع ناقص');

  String? fix(String column, String field) {
    final value = blankToNull(row[column]?.replaceAll('\r\n', '\n'));
    if (value == null) return old[field] as String?;
    return value == deleteWord ? null : value;
  }

  final fixedText = blankToNull(row[Col.fixText]);
  if (fixedText != null && isQuran(old)) {
    throw const _Refused('نص الآيات من Tanzil ولا يُعدَّل من هنا');
  }
  final occasion = fix(Col.fixOccasion, 'occasion');
  final quote = fix(Col.fixVirtueQuote, 'virtue_quote');
  if (quote != old['virtue_quote'] &&
      quote != null &&
      !(old['hadith'] as String? ?? '').contains(quote)) {
    throw const _Refused('«تصحيح الفضل المقتطع» لازم يكون جزء من نص الحديث');
  }
  final record = <String, dynamic>{
    ...old,
    if (old.containsKey('occasion') || occasion != null) 'occasion': occasion,
    'categories': _parseCategories(row[Col.fixCategories]) ?? old['categories'],
    'text_before': fix(Col.fixBefore, 'text_before'),
    'text': fix(Col.fixText, 'text') ?? '',
    'repeat': _parseNumber(row[Col.fixRepeat], Col.fixRepeat) ?? old['repeat'],
    'virtue': fix(Col.fixVirtue, 'virtue'),
    if (old.containsKey('virtue_quote') || quote != null) 'virtue_quote': quote,
    'source_text': fix(Col.fixSource, 'source_text'),
    'vocabulary': fix(Col.fixVocabulary, 'vocabulary'),
    'grade': blankToNull(row[Col.grade]),
    'grade_by': blankToNull(row[Col.gradeBy]),
    'priority': _parseNumber(row[Col.priority], Col.priority),
    'review_note': blankToNull(row[Col.note]),
    'review_status': status,
    'reviewed_by': reviewer,
    'reviewed_at': at.toUtc().toIso8601String().substring(0, 10),
    'approval_hash': null,
  };
  if ((record['text'] as String).isEmpty) throw const _Refused('النص فارغ');
  if (status == ReviewStatus.approved) {
    if (record['source_text'] == null) throw const _Refused('التخريج ناقص');
    if (!isQuran(record) &&
        (record['grade'] == null || record['grade_by'] == null)) {
      throw const _Refused('الحكم أو من حكم به ناقص');
    }
    record['approval_hash'] = approvalHash(record);
  }
  if (contentHash(record) != contentHash(old)) reopenTranslation(record);
  return record;
}

String _sameLines(String text) => text.replaceAll('\r\n', '\n').trim();

int? _parseNumber(String? value, String column) {
  try {
    return parsePositive(value, column);
  } on FormatException catch (e) {
    throw _Refused(e.message);
  }
}

/// Reads a number written with either digit style. Null for an empty cell.
int? parsePositive(String? value, String column) {
  final text = blankToNull(value);
  if (text == null) return null;
  final number = int.tryParse(westernDigits(text));
  if (number == null || number < 1) {
    throw FormatException('«$column» لازم يكون رقم من 1 أو أكبر');
  }
  return number;
}

String westernDigits(String text) => text.replaceAllMapped(
  RegExp('[\u0660-\u0669]'),
  (m) => '${m[0]!.codeUnitAt(0) - 0x0660}',
);

List<String>? _parseCategories(String? value) {
  try {
    return parseCategories(value);
  } on FormatException catch (e) {
    throw _Refused(e.message);
  }
}

/// Reads "صباح + مساء". Returns null for an empty cell.
List<String>? parseCategories(String? value) {
  final text = blankToNull(value);
  if (text == null) return null;
  final wanted = text.split('+').map((p) => p.trim()).toSet();
  final unknown = wanted.difference(categoryNames.values.toSet());
  if (unknown.isNotEmpty) {
    throw FormatException('وقت غير معروف: ${unknown.join('، ')}');
  }
  return [
    for (final MapEntry(:key, value: name) in categoryNames.entries)
      if (wanted.contains(name)) key,
  ];
}
