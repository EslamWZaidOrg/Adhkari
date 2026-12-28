import 'hadeethenc.dart';
import 'importer.dart';
import 'quran.dart';
import 'record.dart';
import 'translation.dart';

const _dataset = 'Tanzil';

/// The questions for the reviewer in [rules] together with those written next
/// to each entry of [selection].
Json withQuranFlags(Json rules, Json selection) => {
  ...rules,
  'flags': {
    ...rules['flags'] as Json,
    for (final entry in _entries(selection))
      if (entry['flags'] != null) quranDuaId(entry): entry['flags'],
  },
};

String quranDuaId(Json entry) => 'quran-${entry['surah']}-${entry['from_aya']}';

List<Json> _entries(Json selection) =>
    (selection['adhkar'] as List).cast<Json>();

/// Supplications from the Quran. The selection names verses and, for a part of
/// a verse, its first and last words, so the text is always cut from Tanzil.
ImportResult importQuranDuas({
  required Json selection,
  required QuranText quran,
  required String version,
  required List<Json> previous,
}) {
  final ids = <String>{};
  final fresh = <Json>[];
  for (final (i, entry) in _entries(selection).indexed) {
    final id = quranDuaId(entry);
    try {
      if (!ids.add(id)) throw const FormatException('duplicate id');
      fresh.add(_toRecord(id, i + 1, entry, version, quran));
    } on FormatException catch (e) {
      throw FormatException('$id: ${e.message}');
    }
  }
  return mergeRecords(fresh: fresh, previous: previous, dataset: _dataset);
}

Json _toRecord(
  String id,
  int order,
  Json entry,
  String version,
  QuranText quran,
) {
  final surah = entry['surah'] as int;
  final from = entry['from_aya'] as int;
  final to = entry['to_aya'] as int;
  final lines = quran
      .textFor([
        {'surah': surah, 'from': from, 'to': to},
      ])
      .split('\n');
  final firstWords = entry['from'] as String?;
  final lastWords = entry['to'] as String?;
  var cutStart = false;
  var cutEnd = false;
  if (firstWords != null) {
    final verse = lines.first;
    // To the end of the verse, with the pause signs after its last word.
    final part = excerpt(verse, firstWords, firstWords);
    final start = verse.indexOf(part);
    cutStart = start > 0;
    lines[0] = verse.substring(start);
  }
  if (lastWords != null) {
    final verse = lines.last;
    final part = excerpt(verse, lastWords, lastWords);
    final end = verse.indexOf(part) + part.length;
    cutEnd = end < verse.length;
    lines[lines.length - 1] = verse.substring(0, end);
  }
  final verses = from == to ? 'الآية $from' : 'الآيات $from–$to';
  final record = <String, dynamic>{
    'id': id,
    'categories': ['quran_duas', ...?entry['categories'] as List?],
    // After the hadiths.
    'order': 3000 + order,
    'occasion': entry['occasion'],
    'text_before': null,
    'text': lines.join('\n'),
    'quran_refs': [
      {
        'surah': surah,
        'from': from,
        'to': to,
        if (cutStart) 'cut_start': true,
        if (cutEnd) 'cut_end': true,
      },
    ],
    'repeat': 1,
    'virtue': null,
    'source_text':
        'القرآن الكريم، سورة ${quran.surahName(surah)}، $verses\n'
        'النص من مشروع Tanzil.net',
    'grade': null,
    'grade_by': null,
    'suggested_grade': null,
    'vocabulary': null,
    'priority': null,
  };
  final occasion = entry['occasion_en'] as String?;
  return {
    ...record,
    'origin': {
      'dataset': _dataset,
      'commit': version,
      'source_id': id,
      'source_hash': contentHash(record),
    },
    'review_status': ReviewStatus.pending,
    'reviewed_by': null,
    'reviewed_at': null,
    'review_note': null,
    'approval_hash': null,
    // There is no licensed translation of the verses, so only the occasion.
    'translation_en': ?occasion == null
        ? null
        : pendingTranslation({
            'text': null,
            'transliteration': null,
            'virtue': null,
            'source_text': null,
            'vocabulary': null,
            'occasion': occasion,
          }),
  };
}
