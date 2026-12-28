import 'arabic.dart';
import 'importer.dart';
import 'quran.dart';
import 'record.dart';
import 'translation.dart';

const _dataset = 'HadeethEnc.com';

/// Rows of a HadeethEnc file by hadith number.
typedef Hadiths = Map<String, Map<String, String>>;

/// Hadith numbers that [selection] (content/hadith_adhkar.json) needs.
Set<String> selectedHadiths(Json selection) => {
  for (final entry in _entries(selection)) ...[
    '${entry['hadith']}',
    if (entry['text_hadith'] != null) '${entry['text_hadith']}',
  ],
};

/// The questions for the reviewer in [rules] together with those written next
/// to each entry of [selection].
Json withHadithFlags(Json rules, Json selection) => {
  ...rules,
  'flags': {
    ...rules['flags'] as Json,
    for (final entry in _entries(selection))
      if (entry['flags'] != null) hadithId(entry): entry['flags'],
  },
};

String hadithId(Json entry) =>
    ['hadith', entry['hadith'], ?entry['part']].join('-');

List<Json> _entries(Json selection) =>
    (selection['adhkar'] as List).cast<Json>();

/// Cuts adhkar out of whole hadiths. The selection only names the first and
/// last words, so every letter and mark of the result comes from the source.
ImportResult importHadeethEnc({
  required Json selection,
  required Hadiths arabic,
  required Hadiths english,
  required String version,
  required QuranText quran,
  required List<Json> previous,
}) {
  final ids = <String>{};
  final fresh = <Json>[];
  for (final (i, entry) in _entries(selection).indexed) {
    final number = '${entry['hadith']}';
    final id = hadithId(entry);
    try {
      if (!ids.add(id)) throw const FormatException('duplicate id');
      fresh.add(
        _toRecord(id, i + 1, entry, arabic, english[number], version, quran),
      );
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
  Hadiths arabic,
  Map<String, String>? english,
  String version,
  QuranText quran,
) {
  final number = '${entry['hadith']}';
  Map<String, String> row(String number) =>
      arabic[number] ?? (throw FormatException('hadith $number is missing'));
  final hadith = row(number)['hadith_text']!.trim();
  final refs = [
    for (final ref in (entry['verses'] as List? ?? const []).cast<List>())
      {'surah': ref[0], 'from': ref[1], 'to': ref[2]},
  ];
  final textRow = row('${entry['text_hadith'] ?? number}');
  final beforeFrom = entry['before_from'] as String?;
  final repeatFrom = entry['repeat_from'] as String?;
  final virtueFrom = entry['virtue_from'] as String?;
  // Cut from the record's own hadith only, never from 'text_hadith'.
  final virtueQuote = virtueFrom == null
      ? null
      : excerpt(
          hadith,
          virtueFrom,
          entry['virtue_to'] as String,
          nth: entry['virtue_nth'] as int?,
          toNth: entry['virtue_to_nth'] as int? ?? 1,
        );
  final record = <String, dynamic>{
    'id': id,
    'categories': entry['categories'],
    // After the morning and evening adhkar.
    'order': 1000 + order,
    'occasion': entry['occasion'],
    'text_before': beforeFrom == null
        ? null
        : excerpt(hadith, beforeFrom, entry['before_to'] as String),
    'text': refs.isNotEmpty
        ? quran.textFor(refs)
        : excerpt(
            textRow['hadith_text']!,
            entry['from'] as String,
            entry['to'] as String,
            nth: entry['nth'] as int?,
            toNth: entry['to_nth'] as int? ?? 1,
          ),
    'quran_refs': refs,
    'repeat': repeatFrom == null ? 1 : statedCount(hadith, repeatFrom),
    'virtue': null,
    'virtue_quote': ?virtueQuote,
    'source_text':
        '${row(number)['takhrij']!.trim()}\n'
        'موسوعة الأحاديث النبوية HadeethEnc.com، رقم $number',
    'grade': blankToNull(row(number)['grade']),
    'grade_by': 'HadeethEnc.com',
    'suggested_grade': null,
    'vocabulary': _filled(row(number)['word_meanings']),
    'hadith': hadith,
    'priority': null,
  };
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
    'translation_en': ?_translation(entry, english, number),
  };
}

Json? _translation(Json entry, Map<String, String>? row, String number) {
  if (row == null && entry['occasion_en'] == null) return null;
  final from = entry['en_from'] as String?;
  if (from != null && row == null) {
    throw const FormatException('the English hadith is missing');
  }
  return pendingTranslation({
    'text': from == null
        ? null
        : excerpt(
            row!['hadith_text']!,
            from,
            entry['en_to'] as String,
            nth: entry['en_nth'] as int?,
            toNth: entry['en_to_nth'] as int? ?? 1,
          ),
    'transliteration': null,
    'virtue': null,
    'source_text': row == null
        ? null
        : '${row['takhrij']!.trim()}\n'
              'Encyclopedia of Prophetic Hadiths, HadeethEnc.com, no. $number',
    'vocabulary': null,
    'occasion': ?entry['occasion_en'],
    'hadith': ?blankToNull(row?['hadith_text']),
  });
}

/// The source marks an empty cell with dots or dashes.
String? _filled(String? value) =>
    RegExp(r'[^\s.\-]').hasMatch(value ?? '') ? blankToNull(value) : null;

/// The part of [source] from the words [from] to the words [to], unchanged.
/// Diacritics in the markers do not matter. [from] must appear once unless
/// [nth] says which one is meant; [to] is the [toNth] one after it starts.
String excerpt(
  String source,
  String from,
  String to, {
  int? nth,
  int toNth = 1,
}) {
  final words = _words(source);
  final starts = _find(words, from);
  if (starts.isEmpty) throw FormatException('"$from" is not in the hadith');
  if (nth == null && starts.length > 1) {
    throw FormatException('"$from" appears ${starts.length} times');
  }
  if (nth != null && nth > starts.length) {
    throw FormatException('"$from" does not appear $nth times');
  }
  final first = starts[(nth ?? 1) - 1];
  final ends = _find(words, to).where((i) => i >= first).toList();
  if (ends.length < toNth) {
    throw FormatException('"$to" does not appear $toNth times after "$from"');
  }
  final last = ends[toNth - 1] + _words(to).length - 1;
  return source.substring(words[first].start, words[last].end);
}

/// The number that the hadith itself states in the words [quote].
int statedCount(String hadith, String quote) {
  if (_find(_words(hadith), quote).isEmpty) {
    throw FormatException('"$quote" is not in the hadith');
  }
  const numbers = {
    'ثلاث': 3, 'ثلاثا': 3, 'اربعا': 4, 'سبع': 7, 'ثلاثين': 30, 'مائه': 100, //
  };
  final total = normalizedWords(quote)
      .map((w) => numbers[w] ?? (w[0] == 'و' ? numbers[w.substring(1)] : null))
      .fold(0, (sum, n) => sum + (n ?? 0));
  if (total == 0) throw FormatException('No number in "$quote"');
  return total;
}

typedef _Word = ({String key, int start, int end});

/// Words with their place in [text], without the punctuation around them.
List<_Word> _words(String text) => [
  for (final match in RegExp(
    r"\p{L}(?:[\p{L}\p{M}\p{N}\u0640\u200C\u200D]|['’‘-](?=\p{L}))*",
    unicode: true,
  ).allMatches(text))
    (key: _key(match[0]!), start: match.start, end: match.end),
];

String _key(String word) {
  final arabic = normalizedWords(word.replaceAll(RegExp('[\u200C\u200D]'), ''));
  return arabic.isEmpty ? word.toLowerCase() : arabic.join();
}

/// Indexes of the words where [phrase] starts.
List<int> _find(List<_Word> words, String phrase) {
  final wanted = _words(phrase).map((w) => w.key).toList();
  return [
    for (var i = 0; i + wanted.length <= words.length; i++)
      if (Iterable<int>.generate(wanted.length)
          .every((j) => words[i + j].key == wanted[j]))
        i,
  ];
}
