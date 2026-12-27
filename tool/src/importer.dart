import 'dart:convert';

import 'package:crypto/crypto.dart';

import 'arabic.dart';
import 'quran.dart';
import 'record.dart';

const _dataset = 'Seen-Arabic/Morning-And-Evening-Adhkar-DB';

class ImportResult {
  ImportResult(this.records, this.reopened);

  final List<Json> records;

  /// Reviewed records that went back to pending because their source changed.
  final List<String> reopened;
}

/// Builds records from the source dataset and merges earlier review decisions.
ImportResult importSeenArabic({
  required List<Json> items,
  required Json rules,
  required QuranText quran,
  required String commit,
  required List<Json> previous,
}) {
  final previousById = {for (final r in previous) r['id'] as String: r};
  final refsByItem = rules['quran_refs'] as Json;
  final records = <Json>[];
  final reopened = <String>[];

  for (final item in items) {
    final fresh = _toRecord(item, refsByItem, quran, commit);
    final old = previousById.remove(fresh['id']);
    if (old == null || old['reviewed_by'] == null) {
      records.add(fresh);
    } else if ((old['origin'] as Json)['source_hash'] ==
        (fresh['origin'] as Json)['source_hash']) {
      records.add(old);
    } else {
      reopened.add(fresh['id'] as String);
      records.add({
        ...fresh,
        'grade': old['grade'],
        'grade_by': old['grade_by'],
        'priority': old['priority'],
        'review_note': old['review_note'],
      });
    }
  }
  // Records from other datasets are not touched by this importer.
  records.addAll(
    previousById.values.where(
      (r) => (r['origin'] as Json)['dataset'] != _dataset,
    ),
  );
  return ImportResult(records, reopened);
}

Json _toRecord(Json item, Json refsByItem, QuranText quran, String commit) {
  final order = item['order'] as int;
  final sourceText = (item['content'] as String).trim();
  final refs = (refsByItem['$order'] as List?) ?? const [];

  var text = sourceText;
  String? before;
  if (refs.isNotEmpty) {
    // Some items end with a citation such as "[البقرة 285 - 286]".
    final match = RegExp(r'^([^﴿]*)﴿([^﴾]*)﴾\.?\s*(\[[^\]]*\])?$')
        .firstMatch(sourceText);
    before = blankToNull(match?[1]);
    text = quran.textFor(refs);
    final claimed = match?[2] ?? sourceText;
    if (consonantSkeleton(claimed) != consonantSkeleton(text)) {
      throw FormatException('Item $order does not match its verses $refs');
    }
  } else if (sourceText.contains('﴿')) {
    throw FormatException('Item $order has a verse without quran_refs');
  }

  final record = <String, dynamic>{
    'id': 'morning-evening-${'$order'.padLeft(3, '0')}',
    'categories': switch (item['type']) {
      0 => ['morning', 'evening'],
      1 => ['morning'],
      2 => ['evening'],
      final other => throw FormatException('Unknown type $other in $order'),
    },
    'order': order,
    'text_before': before,
    'text': text,
    'quran_refs': refs,
    'repeat': item['count'],
    'virtue': blankToNull(item['fadl'] as String?),
    'source_text': blankToNull(item['source'] as String?),
    'grade': null,
    'grade_by': null,
    'suggested_grade': refs.isEmpty
        ? suggestGrade(item['source'] as String? ?? '')
        : null,
    'vocabulary': blankToNull(
      item['explanation_of_hadith_vocabulary'] as String?,
    ),
    'priority': null,
  };
  return {
    ...record,
    'origin': {
      'dataset': _dataset,
      'commit': commit,
      'source_id': '$order',
      'source_hash': sha256
          .convert(utf8.encode(jsonEncode([contentHash(record), sourceText])))
          .toString(),
    },
    'review_status': ReviewStatus.pending,
    'reviewed_by': null,
    'reviewed_at': null,
    'review_note': null,
    'approval_hash': null,
  };
}

/// Quotes the parts of the source that talk about authenticity. It only
/// points the reviewer to them and never states a grade itself.
String? suggestGrade(String source) {
  final parts = source.split(RegExp(r'[،\n]|\.\s')).map((p) => p.trim()).where((
    part,
  ) {
    final words = normalizedWords(part);
    final joined = words.join(' ');
    if (joined.contains('صحيح البخاري') || joined.contains('صحيح مسلم')) {
      return false;
    }
    return words.any((w) => RegExp('حسن|صحح|صحيح|ضعيف|جيد').hasMatch(w));
  });
  return parts.isEmpty ? null : parts.join(' | ');
}

/// Questions for the human reviewer: hand-written ones plus automatic checks.
List<String> flagsFor(Json record, Json rules) {
  final sourceId = (record['origin'] as Json)['source_id'];
  final bare = isQuran(record) ? 0 : countBareWords(record['text'] as String);
  return [
    ...(((rules['flags'] as Json)[sourceId] as List?) ?? const [])
        .cast<String>(),
    if (bare >= 2) 'في النص $bare كلمة بلا تشكيل.',
    if ((record['source_text'] as String? ?? '').contains('‘'))
      'في نص التخريج علامة «‘» بعد اسم أحد العلماء، وتبدو رمزًا تالفًا.',
  ];
}

String buildTodo(List<Json> records, Json rules) {
  final out = StringBuffer('''
# محتوى ناقص أو يحتاج مراجعة

هذا الملف يُولَّد من `tool/import_content.dart`. لا تعدّله يدويًا.
الملاحظات تساؤلات للمراجع وليست تصحيحات، ولم يُعدَّل أي نص بناءً عليها.

## أقسام ناقصة

''');
  for (final section in rules['missing_sections'] as List) {
    out.writeln('- $section');
  }
  String ids(bool Function(Json) test) {
    final found = records.where(test).map((r) => r['order']).join('، ');
    return found.isEmpty ? 'لا يوجد' : found;
  }

  out
    ..writeln('\n## حقول فارغة (بأرقام السجلات)\n')
    ..writeln('- بلا حكم: ${ids((r) => !isQuran(r) && r['grade'] == null)}')
    ..writeln('- بلا فضل: ${ids((r) => r['virtue'] == null)}')
    ..writeln('- بلا معاني كلمات: ${ids((r) => r['vocabulary'] == null)}')
    ..writeln('- بلا أولوية: ${ids((r) => r['priority'] == null)}')
    ..writeln('\n## ملاحظات للمراجع\n');
  for (final record in records) {
    if (record['reviewed_by'] != null) continue;
    for (final flag in flagsFor(record, rules)) {
      out.writeln('- `${record['id']}`: $flag');
    }
  }
  return out.toString();
}
