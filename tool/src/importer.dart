import 'dart:convert';

import 'package:crypto/crypto.dart';

import 'arabic.dart';
import 'quran.dart';
import 'record.dart';
import 'translation.dart';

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
  final refsByItem = rules['quran_refs'] as Json;
  return mergeRecords(
    fresh: [
      for (final item in items) _toRecord(item, refsByItem, quran, commit),
    ],
    previous: previous,
    dataset: _dataset,
  );
}

/// Merges newly read records of one [dataset] with the review decisions in
/// [previous]. Records of other datasets are kept as they are.
ImportResult mergeRecords({
  required List<Json> fresh,
  required List<Json> previous,
  required String dataset,
}) {
  final previousById = {for (final r in previous) r['id'] as String: r};
  final records = <Json>[];
  final reopened = <String>[];

  for (final fresh in fresh) {
    final old = previousById.remove(fresh['id']);
    if (old == null) {
      records.add(fresh);
    } else if (old['reviewed_by'] == null) {
      records.add(_withTranslation(fresh, fresh, old));
    } else if ((old['origin'] as Json)['source_hash'] ==
        (fresh['origin'] as Json)['source_hash']) {
      records.add(_withTranslation(old, fresh, old));
    } else {
      reopened.add(fresh['id'] as String);
      records.add({
        ..._withTranslation(fresh, fresh, old),
        'grade': old['grade'],
        'grade_by': old['grade_by'],
        'priority': old['priority'],
        'review_note': old['review_note'],
      });
    }
  }
  records.addAll(
    previousById.values.where(
      (r) => (r['origin'] as Json)['dataset'] != dataset,
    ),
  );
  return ImportResult(records, reopened);
}

/// The translation has its own reviewer. A reviewed one stays while its source
/// and the Arabic it belongs to are the same, and is read again otherwise.
Json _withTranslation(Json base, Json fresh, Json old) {
  final before = old['translation_en'] as Json?;
  final now = fresh['translation_en'] as Json?;
  if (now != null &&
      (before?['reviewed_by'] == null ||
          before!['source_hash'] != now['source_hash'])) {
    return {...base, 'translation_en': now};
  }
  if (before == null) return base;
  final record = {...base, 'translation_en': before};
  if (contentHash(base) != contentHash(old)) reopenTranslation(record);
  return record;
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

/// Puts records in more categories, listed by category in rules['also_in'].
/// Kept apart from 'categories', which is part of what a reviewer approved.
void addMemberships(List<Json> records, Json rules) {
  final extra = <String, List<String>>{};
  final ids = {for (final r in records) r['id']};
  for (final MapEntry(:key, :value)
      in (rules['also_in'] as Json? ?? const <String, dynamic>{}).entries) {
    for (final id in (value as List).cast<String>()) {
      if (!ids.contains(id)) {
        throw FormatException('also_in: no record "$id"');
      }
      (extra[id] ??= []).add(key);
    }
  }
  for (final record in records) {
    final added = extra[record['id']]
        ?.where((c) => !(record['categories'] as List).contains(c))
        .toList();
    record.remove('also_in');
    if (added != null && added.isNotEmpty) record['also_in'] = added;
  }
}

/// Marks the records of rules['withheld']: doubtful texts that stay in the
/// review sheet but do not ship in any build until a reviewer approves them.
void markWithheld(List<Json> records, Json rules) {
  final withheld = {...?(rules['withheld'] as List?)?.cast<String>()};
  for (final record in records) {
    record.remove('withheld');
    if (withheld.remove(record['id'])) record['withheld'] = true;
  }
  if (withheld.isNotEmpty) {
    throw FormatException('withheld: no record "${withheld.first}"');
  }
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
    // Choosing what is "best" is an editorial decision, not the source's.
    if ((record['also_in'] as List?)?.contains('best') ?? false) 'أُضيف إلى قسم «أفضل الأذكار والأدعية» باختيار تحريري. أكّد ذلك أو ارفضه.',
    if (bare >= 2) 'في النص $bare كلمة بلا تشكيل.',
    if ((record['source_text'] as String? ?? '').contains('‘'))
      'في نص التخريج علامة «‘» بعد اسم أحد العلماء، وتبدو رمزًا تالفًا.',
  ];
}

/// Just the number for the first dataset, whose ids all start the same way.
String _shortId(Json record) =>
    (record['origin'] as Json)['dataset'] == _dataset
    ? '${record['order']}'
    : record['id'] as String;

String buildTodo(List<Json> records, Json rules) {
  final out = StringBuffer('''
# محتوى ناقص أو يحتاج مراجعة

هذا الملف يُولَّد من `tool/import_content.dart`. لا تعدّله يدويًا.
الملاحظات تساؤلات للمراجع وليست تصحيحات، ولم يُعدَّل أي نص بناءً عليها.

## أقسام ناقصة

''');
  final present = {for (final r in records) ...shownCategories(r)};
  final missing = {...rules['missing_sections'] as Json}
    ..removeWhere((category, _) => present.contains(category));
  if (missing.isEmpty) out.writeln('لا يوجد');
  for (final section in missing.values) {
    out.writeln('- $section');
  }
  String ids(bool Function(Json) test) {
    final found = records.where(test).map(_shortId).join('، ');
    return found.isEmpty ? 'لا يوجد' : found;
  }

  out
    ..writeln('\n## حقول فارغة (بأرقام السجلات)\n')
    ..writeln('- بلا حكم: ${ids((r) => !isQuran(r) && r['grade'] == null)}')
    ..writeln('- بلا فضل: ${ids((r) => r['virtue'] == null)}')
    ..writeln('- بلا معاني كلمات: ${ids((r) => r['vocabulary'] == null)}')
    ..writeln(
      '- بلا عدد في المصدر (وُضع 1): '
      '${ids((r) => r['hadith'] != null && r['repeat'] == 1)}',
    )
    ..writeln('- بلا أولوية: ${ids((r) => r['priority'] == null)}')
    ..writeln(
      '- بلا ترجمة إنجليزية للنص: '
      '${ids((r) => (r['translation_en'] as Json?)?['text'] == null)}',
    )
    ..writeln('\n## ملاحظات للمراجع\n');
  for (final record in records) {
    if (record['reviewed_by'] != null) continue;
    for (final flag in flagsFor(record, rules)) {
      out.writeln('- `${record['id']}`: $flag');
    }
  }
  return out.toString();
}
