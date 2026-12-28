import 'quran.dart';
import 'record.dart';
import 'translation.dart';

/// Returns every problem found. An empty list means the content is valid.
List<String> validateRecords(List<Json> records, QuranText quran) {
  final errors = <String>[];
  final ids = <Object?>{};
  for (final record in records) {
    final id = record['id'];
    void check(bool ok, String message) {
      if (!ok) errors.add('$id: $message');
    }

    bool filled(String key) => blankToNull(record[key] as String?) != null;

    check(id is String && id.isNotEmpty, 'missing id');
    check(ids.add(id), 'duplicate id');
    check(filled('text'), 'empty text');
    check((record['repeat'] as int? ?? 0) >= 1, 'repeat is less than 1');
    final categories = record['categories'] as List;
    check(
      categories.isNotEmpty && categories.every(allCategories.contains),
      'bad categories $categories',
    );
    final alsoIn = record['also_in'] as List? ?? const [];
    check(
      alsoIn.every((c) => allCategories.contains(c) && !categories.contains(c)),
      'bad extra categories $alsoIn',
    );
    final quote = record['virtue_quote'] as String?;
    if (quote != null) {
      check(
        quote.isNotEmpty &&
            quote == quote.trim() &&
            (record['hadith'] as String? ?? '').contains(quote),
        'the quoted virtue is not a part of the hadith',
      );
    }
    if (shownCategories(record).contains(hadithsCategory)) {
      check(
        shownCategories(record).length == 1,
        'a short hadith cannot be in another category',
      );
      check(record['repeat'] == 1, 'a short hadith is not counted');
    }
    final status = record['review_status'];
    check(ReviewStatus.all.contains(status), 'unknown status $status');

    if (isQuran(record)) {
      try {
        check(_matchesVerses(record, quran), 'verse text differs from Tanzil');
      } on FormatException catch (e) {
        errors.add('$id: ${e.message}');
      }
    }
    errors.addAll(validateTranslation(record).map((e) => '$id: $e'));
    if (status == ReviewStatus.approved) {
      check(filled('source_text'), 'approved without a source');
      check(filled('reviewed_by'), 'approved without a reviewer');
      check(filled('reviewed_at'), 'approved without a review date');
      if (!isQuran(record)) {
        check(
          filled('grade') && filled('grade_by'),
          'approved without a grade and its author',
        );
      }
      check(
        record['approval_hash'] == approvalHash(record),
        'changed after approval',
      );
    }
  }
  return errors;
}

/// Whether the text is the referenced verses, one per line. A reference marked
/// 'cut_start' or 'cut_end' may hold only the end of its first verse or the
/// start of its last one, cut between words and otherwise unchanged.
bool _matchesVerses(Json record, QuranText quran) {
  final lines = (record['text'] as String).split('\n');
  var line = 0;
  for (final ref in (record['quran_refs'] as List).cast<Json>()) {
    final verses = quran.textFor([ref]).split('\n');
    if (line + verses.length > lines.length) return false;
    for (final (i, verse) in verses.indexed) {
      final text = lines[line++];
      final cutStart = i == 0 && ref['cut_start'] == true;
      final cutEnd = i == verses.length - 1 && ref['cut_end'] == true;
      if (!cutStart && !cutEnd) {
        if (text != verse) return false;
        continue;
      }
      // A mark that says the verse is cut must be true.
      if (text.isEmpty || text == verse || text != text.trim()) return false;
      final padded = ' $verse ';
      final wanted = '${cutStart ? ' ' : ''}$text${cutEnd ? ' ' : ''}';
      final found = switch ((cutStart, cutEnd)) {
        (true, true) => padded.contains(wanted),
        (true, false) => padded.endsWith('$wanted '),
        _ => padded.startsWith(' $wanted'),
      };
      if (!found) return false;
    }
  }
  return line == lines.length;
}
